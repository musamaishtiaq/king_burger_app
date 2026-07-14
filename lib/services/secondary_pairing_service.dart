import '../api/api_exception.dart';
import '../models/device/secondary_account.dart';
import '../services/app_mode_service.dart';
import '../services/app_subscription_service.dart';
import '../services/auth_session_service.dart';
import '../services/device_pairing_service.dart';
import '../utils/device_pairing_payload.dart';
import '../utils/reference_key.dart';
import '../widgets/dbHelper.dart';

class SecondaryPairResult {
  const SecondaryPairResult({required this.success, this.errorMessage});

  final bool success;
  final String? errorMessage;
}

/// Pairs a Secondary device to a shop account (API or local DB fallback).
class SecondaryPairingService {
  SecondaryPairingService._();

  static final SecondaryPairingService instance = SecondaryPairingService._();

  final DbHelper _db = DbHelper();

  bool get isPaired => AppModeService.instance.isSecondaryPaired;

  Future<SecondaryAccount?> getPairedAccount() async {
    final localId = AppModeService.instance.pairedSecondaryLocalId;
    if (localId == null) return null;
    return _db.getSecondaryAccount(localId);
  }

  Future<bool> pairByReferenceKey(String rawKey) async {
    final result = await pairByReferenceKeyDetailed(rawKey);
    return result.success;
  }

  Future<SecondaryPairResult> pairByReferenceKeyDetailed(String rawKey) async {
    final key = DevicePairingPayload.extractReferenceKey(rawKey);
    if (key == null || key.length < 6) {
      return const SecondaryPairResult(
        success: false,
        errorMessage: 'Invalid pairing reference from the server.',
      );
    }

    if (AppSubscriptionService.instance.useCloudPairing) {
      return _pairViaApi(key);
    }
    final ok = await _pairLocally(key);
    return SecondaryPairResult(
      success: ok,
      errorMessage: ok ? null : 'Secondary account not found on this device.',
    );
  }

  Future<SecondaryPairResult> _pairViaApi(String key) async {
    const maxAttempts = 3;
    const retryDelay = Duration(milliseconds: 800);

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final session = await DevicePairingService.instance.pair(
          referenceKey: key,
          deviceType: 'secondary',
        );

        final localAccount = await _db.getSecondaryAccountByReferenceKey(key);
        await AppModeService.instance.setSecondaryPairing(
          referenceKey: key,
          identifierLetter: session.identifierLetter ??
              localAccount?.identifierLetter,
          pairedSecondaryLocalId: localAccount?.localId,
          pairedSecondaryAccountId: session.secondaryAccountId,
        );

        if (localAccount != null) {
          await _db.updateSecondaryAccount(
            localAccount.copyWith(pairedAtMs: DateTime.now().millisecondsSinceEpoch),
          );
        }
        return const SecondaryPairResult(success: true);
      } on ApiException catch (e) {
        if (e.blocksCloudSync) {
          await AppSubscriptionService.instance.applySubscriptionBlock(e);
          return SecondaryPairResult(
            success: false,
            errorMessage: e.message.isNotEmpty
                ? e.message
                : 'Could not complete pairing with the server.',
          );
        }
        if (attempt < maxAttempts && _isRetryablePairError(e)) {
          await Future<void>.delayed(retryDelay);
          continue;
        }
        return SecondaryPairResult(
          success: false,
          errorMessage: e.message.isNotEmpty
              ? e.message
              : 'Could not complete pairing with the server.',
        );
      } catch (e) {
        if (attempt < maxAttempts) {
          await Future<void>.delayed(retryDelay);
          continue;
        }
        return SecondaryPairResult(
          success: false,
          errorMessage: e.toString(),
        );
      }
    }

    return const SecondaryPairResult(
      success: false,
      errorMessage: 'Could not complete pairing with the server.',
    );
  }

  bool _isRetryablePairError(ApiException error) {
    if (error.isNotFound || error.isPairingAssignmentExpired) return true;
    final status = error.statusCode;
    if (status == 408 || status == 429) return true;
    if (status == 502 || status == 503 || status == 504) return true;
    if (status != null && status >= 500) return true;
    return error.message.toLowerCase().contains('transient');
  }

  Future<bool> _pairLocally(String key) async {
    final account = await _db.getSecondaryAccountByReferenceKey(key);
    if (account == null || !account.isActive || account.localId == null) {
      return false;
    }

    await AppModeService.instance.setSecondaryPairing(
      referenceKey: account.referenceKey,
      identifierLetter: account.identifierLetter,
      pairedSecondaryLocalId: account.localId,
      pairedSecondaryAccountId: account.accountId,
    );
    await _db.updateSecondaryAccount(
      account.copyWith(pairedAtMs: DateTime.now().millisecondsSinceEpoch),
    );
    return true;
  }

  Future<void> unpair() async {
    if (AppSubscriptionService.instance.useCloudPairing) {
      await DevicePairingService.instance.unpairDevice();
    }

    final account = await getPairedAccount();
    if (account != null) {
      await _db.updateSecondaryAccount(account.copyWith(pairedAtMs: null));
    }
    await AppModeService.instance.clearSecondaryPairing();
  }

  Future<bool> validatePairedAccountStillActive() async {
    if (!isPaired) return false;

    if (AppSubscriptionService.instance.useCloudPairing) {
      if (!AuthSessionService.instance.hasDeviceSession) {
        await unpair();
        return false;
      }
      return true;
    }

    final account = await getPairedAccount();
    if (account == null || !account.isActive) {
      await unpair();
      return false;
    }
    return true;
  }

  Future<String> generateUniqueReferenceKey() async {
    return ReferenceKeyGenerator.generateSecondaryKey(_db);
  }
}
