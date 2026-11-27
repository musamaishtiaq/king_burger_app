import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/app_settings_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_prefs.dart';
import '../utils/app_theme_controller.dart';
import '../utils/app_theme_extensions.dart';
import '../widgets/dropdownField.dart';

class PrinterSettingsScreen extends StatefulWidget {
  @override
  _PrinterSettingsScreenState createState() => _PrinterSettingsScreenState();
}

const String _defaultPrinterIp = '192.168.0.100';

bool _isValidIpv4(String s) {
  final parts = s.trim().split('.');
  if (parts.length != 4) return false;
  for (final part in parts) {
    if (part.isEmpty) return false;
    final n = int.tryParse(part);
    if (n == null || n < 0 || n > 255) return false;
  }
  return true;
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late bool _isLoading;
  String _storeName = "My Store";
  String? _receiptLogoPath;
  String _printerIp = _defaultPrinterIp;
  String _selectedHour = '09';
  String _selectedMinute = '00';
  String _selectedAmPm = 'AM';

  final List<String> _hours = List.generate(
    12,
    (index) => (index + 1).toString().padLeft(2, '0'),
  );
  final List<String> _minutes = List.generate(
    60,
    (index) => index.toString().padLeft(2, '0'),
  );
  final List<String> _amPm = ['AM', 'PM'];

  bool _enableDelete = false;
  bool _enableReporting = false;
  bool _defaultHomeDelivery = false;
  String _appThemeMode = AppThemeController.modeLight;
  String _appLetter = 'A';
  int _orderNoMaxLength = 4;

  final List<String> _letters = List.generate(
    26,
    (i) => String.fromCharCode(65 + i),
  );
  final List<String> _orderLengthOptions = ['3', '4', '5', '6'];

  @override
  void initState() {
    super.initState();
    _isLoading = true;
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = AppSettingsService.instance;

    _storeName =
        await settings.getString(AppPrefs.storeName) ?? 'My Store';
    _printerIp =
        await settings.getString(AppPrefs.printerIp) ?? _defaultPrinterIp;
    final savedTime = await settings.getString(AppPrefs.timeLimit) ??
        '$_selectedHour:$_selectedMinute $_selectedAmPm';
    final timeParts = savedTime.split(RegExp(r'[: ]'));
    _selectedHour = timeParts[0].padLeft(2, '0');
    _selectedMinute = timeParts[1].padLeft(2, '0');
    _selectedAmPm = timeParts[2];

    _enableDelete =
        await settings.getBool(AppPrefs.enableDelete, defaultValue: false);
    _enableReporting =
        await settings.getBool(AppPrefs.enableReporting, defaultValue: false);
    _defaultHomeDelivery = await settings.getBool(
      AppPrefs.defaultHomeDeliveryEnabled,
      defaultValue: false,
    );
    _appThemeMode = await settings.getString(AppThemeController.prefKey) ??
        AppThemeController.modeLight;
    if (_appThemeMode != AppThemeController.modeDark) {
      _appThemeMode = AppThemeController.modeLight;
    }
    _appLetter = await settings.getString(AppPrefs.appLetter) ?? 'A';
    _orderNoMaxLength = await settings.getInt(
      AppPrefs.orderNoMaxLength,
      defaultValue: 4,
    );

    final logoPath =
        (await settings.getString(AppPrefs.receiptLogoPath))?.trim();
    if (logoPath != null && logoPath.isNotEmpty) {
      if (await File(logoPath).exists()) {
        _receiptLogoPath = logoPath;
      } else {
        await settings.remove(AppPrefs.receiptLogoPath);
        _receiptLogoPath = null;
      }
    } else {
      _receiptLogoPath = null;
    }

    Timer(const Duration(milliseconds: 300), () {
      setState(() => _isLoading = false);
    });
  }

  Future<void> _setSettings() async {
    final settings = AppSettingsService.instance;
    await settings.setString(AppPrefs.storeName, _storeName);
    await settings.setString(AppPrefs.printerIp, _printerIp.trim());
    await settings.setString(
      AppPrefs.timeLimit,
      '$_selectedHour:$_selectedMinute $_selectedAmPm',
    );

    await settings.setBool(AppPrefs.enableDelete, _enableDelete);
    await settings.setBool(AppPrefs.enableReporting, _enableReporting);
    await settings.setBool(
      AppPrefs.defaultHomeDeliveryEnabled,
      _defaultHomeDelivery,
    );
    await settings.setString(AppThemeController.prefKey, _appThemeMode);
    await settings.setString(AppPrefs.appLetter, _appLetter);
    await settings.setInt(AppPrefs.orderNoMaxLength, _orderNoMaxLength);

    final logo = _receiptLogoPath?.trim();
    if (logo == null || logo.isEmpty) {
      await settings.remove(AppPrefs.receiptLogoPath);
    } else {
      await settings.setString(AppPrefs.receiptLogoPath, logo);
    }
  }

  Future<void> _pickReceiptLogo() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) return;
    final src = File(path);
    if (!await src.exists()) return;

    final root = await getApplicationDocumentsDirectory();
    final ext = p.extension(path).toLowerCase();
    const allowed = {'.png', '.jpg', '.jpeg', '.gif', '.webp'};
    final safeExt = allowed.contains(ext) ? ext : '.png';
    final destPath = p.join(root.path, 'receipt_logo$safeExt');
    await src.copy(destPath);

    await AppSettingsService.instance.setString(
      AppPrefs.receiptLogoPath,
      destPath,
    );

    if (mounted) {
      setState(() => _receiptLogoPath = destPath);
    }
  }

  Future<void> _clearReceiptLogo() async {
    final path = _receiptLogoPath?.trim();
    if (path != null && path.isNotEmpty) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    await AppSettingsService.instance.remove(AppPrefs.receiptLogoPath);
    if (mounted) setState(() => _receiptLogoPath = null);
  }

  Future<void> _saveSettings() async {
    await _setSettings();
    await AppThemeController.instance.setModeString(_appThemeMode);
    _showDialog('Settings saved successfully!');
  }

  Future<void> _resetSettings() async {
    await _clearReceiptLogo();

    _storeName = "My Store";
    _printerIp = _defaultPrinterIp;
    _selectedHour = '09';
    _selectedMinute = '00';
    _selectedAmPm = 'AM';

    _enableDelete = false;
    _enableReporting = false;
    _defaultHomeDelivery = false;
    _appThemeMode = AppThemeController.modeLight;
    _appLetter = 'A';
    _orderNoMaxLength = 4;

    await _setSettings();
    await AppThemeController.instance.setModeString(_appThemeMode);
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
    _showDialog('Settings reset to default successfully!');
  }

  void _showDialog(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          content: Text(message),
          actions: [
            TextButton(
              child: const Text('OK'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 10),
              Text('Loading settings...'),
            ],
          ),
        ),
      );
    }

    final hasLogo =
        _receiptLogoPath != null && _receiptLogoPath!.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Printer Settings')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.store, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Store Information',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: _storeName,
                      decoration: const InputDecoration(
                        labelText: 'Store Name',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      onChanged: (val) => _storeName = val,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Please enter a store name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Receipt logo',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Optional. Prints centered above the store name (~0.75" image) on 80mm slips.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: hasLogo
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                File(_receiptLogoPath!),
                                height: 96,
                                fit: BoxFit.contain,
                              ),
                            )
                          : Container(
                              height: 72,
                              width: double.infinity,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: context.extras.chipFill,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'No logo selected',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickReceiptLogo,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text('Choose logo'),
                        ),
                        if (hasLogo)
                          OutlinedButton.icon(
                            onPressed: _clearReceiptLogo,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Remove'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: _printerIp,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Printer IP',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      onChanged: (val) => _printerIp = val,
                      validator: (val) {
                        final t = val?.trim() ?? '';
                        if (t.isEmpty) {
                          return 'Please enter printer IP';
                        }
                        if (!_isValidIpv4(t)) {
                          return 'Please enter a valid IP address';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.settings, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(
                          'App Settings',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable Delete'),
                      subtitle: const Text(
                        'Allow deletion of orders, products, and categories',
                      ),
                      value: _enableDelete,
                      onChanged: (val) {
                        setState(() => _enableDelete = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable Reporting'),
                      subtitle: const Text(
                        'Allow generating sales reports on the Report screen',
                      ),
                      value: _enableReporting,
                      onChanged: (val) {
                        setState(() => _enableReporting = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Default home delivery'),
                      subtitle: const Text(
                        'When on, new orders start as home delivery (use on a delivery device; leave off for takeaway)',
                      ),
                      value: _defaultHomeDelivery,
                      onChanged: (val) {
                        setState(() => _defaultHomeDelivery = val);
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'App mode',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Light (default) or dark appearance for the whole app',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: AppThemeController.modeLight,
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode_outlined),
                        ),
                        ButtonSegment(
                          value: AppThemeController.modeDark,
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode_outlined),
                        ),
                      ],
                      selected: {_appThemeMode},
                      onSelectionChanged: (selection) {
                        setState(
                          () => _appThemeMode = selection.first,
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownField(
                            label: 'App Letter',
                            value: _appLetter,
                            items: _letters,
                            onChanged: (val) {
                              setState(() => _appLetter = val!);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownField(
                            label: 'Order No Length',
                            value: _orderNoMaxLength.toString(),
                            items: _orderLengthOptions,
                            onChanged: (val) {
                              setState(
                                () => _orderNoMaxLength = int.parse(val!),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.access_time, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Shift Time Settings',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownField(
                            label: 'Hour',
                            value: _selectedHour,
                            items: _hours,
                            onChanged: (value) {
                              setState(() {
                                _selectedHour = value!;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownField(
                            label: 'Minute',
                            value: _selectedMinute,
                            items: _minutes,
                            onChanged: (value) {
                              setState(() {
                                _selectedMinute = value!;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownField(
                            label: 'AM/PM',
                            value: _selectedAmPm,
                            items: _amPm,
                            onChanged: (value) {
                              setState(() {
                                _selectedAmPm = value!;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        _formKey.currentState!.save();
                        _saveSettings();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Save Settings'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _isLoading = true;
                      });
                      _resetSettings();
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: context.extras.mutedFill,
                      foregroundColor: context.colorScheme.onSurface,
                    ),
                    child: const Text('Reset Settings'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
