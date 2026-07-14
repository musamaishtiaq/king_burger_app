import '../api/api_client.dart';
import '../api/endpoints/secondary_accounts_api.dart';
import '../models/device/app_mode.dart';
import '../models/device/secondary_account.dart';
import '../services/app_mode_service.dart';
import '../services/auth_session_service.dart';
import '../services/sync_manager.dart';
import '../utils/reference_key.dart';
import '../widgets/dbHelper.dart';

/// Secondary account CRUD: local SQLite always; cloud API when Primary + owner JWT.
class SecondaryAccountsService {
  SecondaryAccountsService._();

  static final SecondaryAccountsService instance = SecondaryAccountsService._();

  final DbHelper _db = DbHelper();
  final SecondaryAccountsApi _api =
      SecondaryAccountsApi(ApiClient.instance);

  bool get canUseCloud {
    if (!SyncManager.instance.canSync) return false;
    if (AppModeService.instance.appMode != AppMode.primary) return false;
    return AuthSessionService.instance.activeKind != AuthTokenKind.device;
  }

  Future<List<SecondaryAccount>> listAccounts() async {
    if (canUseCloud) {
      try {
        final shopId = AuthSessionService.instance.shopId!;
        final remote = await _api.list(shopId);
        await _syncRemoteToLocal(remote);
        return _db.getSecondaryAccounts();
      } catch (_) {
        // Fall back to local cache when offline.
      }
    }
    return _db.getSecondaryAccounts();
  }

  Future<SecondaryAccount> createAccount({
    required String identifierLetter,
    String? label,
  }) async {
    if (canUseCloud) {
      final shopId = AuthSessionService.instance.shopId!;
      final created = await _api.create(
        shopId: shopId,
        identifierLetter: identifierLetter,
        label: label,
      );
      final localId = await _db.insertSecondaryAccount(created);
      return created.copyWith(localId: localId);
    }

    final referenceKey = await ReferenceKeyGenerator.generateSecondaryKey(_db);
    final account = SecondaryAccount(
      accountId: AppModeService.generateUuidV4(),
      identifierLetter: identifierLetter,
      referenceKey: referenceKey,
      displayName: label,
    );
    final localId = await _db.insertSecondaryAccount(account);
    return account.copyWith(localId: localId);
  }

  Future<SecondaryAccount> updateAccount(SecondaryAccount account) async {
    if (canUseCloud) {
      final shopId = AuthSessionService.instance.shopId!;
      final updated = await _api.update(
        shopId: shopId,
        accountId: account.accountId,
        identifierLetter: account.identifierLetter,
        label: account.displayName,
        isActive: account.isActive,
      );
      final merged = updated.copyWith(
        localId: account.localId,
        pairedAtMs: account.isActive ? account.pairedAtMs : null,
      );
      await _db.updateSecondaryAccount(merged);
      return merged;
    }

    await _db.updateSecondaryAccount(account);
    return account;
  }

  Future<void> deactivateAccount(SecondaryAccount account) async {
    if (canUseCloud && account.accountId.isNotEmpty) {
      final shopId = AuthSessionService.instance.shopId!;
      await _api.deactivate(
        shopId: shopId,
        accountId: account.accountId,
      );
    }
    if (account.localId != null) {
      await _db.deleteSecondaryAccount(account.localId!);
    }
  }

  Future<void> _syncRemoteToLocal(List<SecondaryAccount> remote) async {
    final local = await _db.getSecondaryAccounts();
    final localByAccountId = {
      for (final item in local) item.accountId: item,
    };
    final remoteIds = <String>{};

    for (final item in remote) {
      remoteIds.add(item.accountId);
      final existing = localByAccountId[item.accountId];
      final merged = item.copyWith(
        localId: existing?.localId,
        pairedAtMs: existing?.pairedAtMs,
        createdAtMs: existing?.createdAtMs,
      );
      if (existing?.localId != null) {
        await _db.updateSecondaryAccount(merged);
      } else {
        await _db.insertSecondaryAccount(merged);
      }
    }

    for (final item in local) {
      if (item.accountId.isNotEmpty && !remoteIds.contains(item.accountId)) {
        if (item.localId != null) {
          await _db.deleteSecondaryAccount(item.localId!);
        }
      }
    }
  }
}
