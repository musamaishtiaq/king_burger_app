import 'package:flutter/material.dart';

import '../../../models/device/secondary_account.dart';
import '../../../services/app_settings_service.dart';
import '../../../services/secondary_accounts_service.dart';
import '../../../utils/app_prefs.dart';
import '../../../utils/layout_breakpoints.dart';
import '../../../widgets/dbHelper.dart';

class SecondaryAccountFormScreen extends StatefulWidget {
  const SecondaryAccountFormScreen({super.key, this.account});

  final SecondaryAccount? account;

  @override
  State<SecondaryAccountFormScreen> createState() =>
      _SecondaryAccountFormScreenState();
}

class _SecondaryAccountFormScreenState extends State<SecondaryAccountFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final DbHelper _db = DbHelper();

  late final TextEditingController _nameController;

  String? _selectedLetter;
  bool _isActive = true;
  bool _saving = false;
  List<String> _usedLetters = [];
  List<String> _reservedLetters = [];

  bool get _isEditing => widget.account != null;

  static const _letters = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _nameController = TextEditingController(text: account?.displayName ?? '');
    _selectedLetter = account?.identifierLetter;
    _isActive = account?.isActive ?? true;
    _loadUsedLetters();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadUsedLetters() async {
    final accounts = await _db.getSecondaryAccounts();
    final primaryLetter =
        ((await AppSettingsService.instance.getString(AppPrefs.appLetter)) ??
                'A')
            .toUpperCase();
    if (!mounted) return;
    setState(() {
      _usedLetters = accounts
          .where((a) => a.localId != widget.account?.localId)
          .map((a) => a.identifierLetter)
          .toList();
      _reservedLetters = [primaryLetter];
    });
  }

  List<String> get _availableLetters {
    return _letters
        .where(
          (l) =>
              (!_usedLetters.contains(l) && !_reservedLetters.contains(l)) ||
              l == _selectedLetter,
        )
        .toList();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedLetter == null) return;

    setState(() => _saving = true);
    try {
      final displayName = _nameController.text.trim();

      if (_isEditing) {
        final updated = widget.account!.copyWith(
          identifierLetter: _selectedLetter!,
          displayName: displayName.isEmpty ? null : displayName,
          isActive: _isActive,
        );
        await SecondaryAccountsService.instance.updateAccount(updated);
      } else {
        await SecondaryAccountsService.instance.createAccount(
          identifierLetter: _selectedLetter!,
          label: displayName.isEmpty ? null : displayName,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit secondary account' : 'Add secondary account'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalScreenPadding(context),
                16,
                horizontalScreenPadding(context),
                24,
              ),
              children: [
                Text(
                  'Platform billing for extra devices is managed in Subscription. '
                  'Your first secondary counter is included free.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _selectedLetter,
                  decoration: const InputDecoration(
                    labelText: 'Order letter',
                    border: OutlineInputBorder(),
                    helperText: 'Used in order numbers, e.g. B_0001',
                  ),
                  items: _availableLetters
                      .map(
                        (letter) => DropdownMenuItem(
                          value: letter,
                          child: Text(letter),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _selectedLetter = value),
                  validator: (value) =>
                      value == null ? 'Select an identifier letter' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Label (optional)',
                    hintText: 'e.g. Delivery counter',
                    border: OutlineInputBorder(),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: _isActive,
                  onChanged: (value) => setState(() => _isActive = value),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isEditing ? 'Save changes' : 'Create account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
