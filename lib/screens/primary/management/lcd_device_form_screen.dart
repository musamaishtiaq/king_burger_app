import 'package:flutter/material.dart';

import '../../../models/category.dart';
import '../../../models/device/lcd_device.dart';
import '../../../services/lcd_devices_service.dart';
import '../../../utils/layout_breakpoints.dart';
import '../../../widgets/dbHelper.dart';

class LcdDeviceFormScreen extends StatefulWidget {
  const LcdDeviceFormScreen({super.key, this.device});

  final LcdDevice? device;

  @override
  State<LcdDeviceFormScreen> createState() => _LcdDeviceFormScreenState();
}

class _LcdDeviceFormScreenState extends State<LcdDeviceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final DbHelper _db = DbHelper();

  late final TextEditingController _nameController;
  late final TextEditingController _refreshController;
  late final TextEditingController _durationController;
  late final TextEditingController _slotsController;

  List<Category> _categories = [];
  Set<int> _selectedCategoryIds = {};
  bool _showItemAggregate = true;
  bool _showReadyColumn = false;
  bool _isActive = true;
  bool _saving = false;

  bool get _isEditing => widget.device != null;

  @override
  void initState() {
    super.initState();
    final device = widget.device;
    _nameController = TextEditingController(text: device?.deviceName ?? '');
    _refreshController = TextEditingController(
      text: '${device?.refreshIntervalSeconds ?? 10}',
    );
    _durationController = TextEditingController(
      text: '${device?.processingDurationSeconds ?? 300}',
    );
    _slotsController = TextEditingController(
      text: '${device?.maxConcurrentProcessingOrders ?? 3}',
    );
    _showItemAggregate = device?.showItemAggregate ?? true;
    _showReadyColumn = device?.showReadyColumn ?? false;
    _isActive = device?.isActive ?? true;
    _selectedCategoryIds = {...?device?.showCategoryIds};
    _loadCategories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _refreshController.dispose();
    _durationController.dispose();
    _slotsController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final categories = await _db.getCategories();
    if (!mounted) return;
    setState(() => _categories = categories);
  }

  int? _parsePositiveInt(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 1) return null;
    return parsed;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final refresh = _parsePositiveInt(_refreshController.text)!;
      final duration = _parsePositiveInt(_durationController.text)!;
      final slots = _parsePositiveInt(_slotsController.text)!;

      if (_isEditing) {
        final updated = widget.device!.copyWith(
          deviceName: _nameController.text.trim(),
          refreshIntervalSeconds: refresh,
          processingDurationSeconds: duration,
          maxConcurrentProcessingOrders: slots,
          showCategoryIds: _selectedCategoryIds.toList(),
          showItemAggregate: _showItemAggregate,
          showReadyColumn: _showReadyColumn,
          isActive: _isActive,
        );
        await LcdDevicesService.instance.updateDevice(updated);
      } else {
        final device = LcdDevice(
          deviceId: '',
          deviceName: _nameController.text.trim(),
          referenceKey: '',
          refreshIntervalSeconds: refresh,
          processingDurationSeconds: duration,
          maxConcurrentProcessingOrders: slots,
          showCategoryIds: _selectedCategoryIds.toList(),
          showItemAggregate: _showItemAggregate,
          showReadyColumn: _showReadyColumn,
          isActive: _isActive,
        );
        await LcdDevicesService.instance.createDevice(device);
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
        title: Text(_isEditing ? 'Edit LCD device' : 'Add LCD device'),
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
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Device name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a device name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _refreshController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Refresh interval (seconds)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      _parsePositiveInt(value) == null ? 'Enter a valid number' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _durationController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Processing timer (seconds)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      _parsePositiveInt(value) == null ? 'Enter a valid number' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _slotsController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max concurrent processing orders',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      _parsePositiveInt(value) == null ? 'Enter a valid number' : null,
                ),
                const SizedBox(height: 20),
                Text(
                  'Category filter',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Leave all unselected to show every order on this LCD.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((category) {
                    final id = category.id;
                    if (id == null) return const SizedBox.shrink();
                    final selected = _selectedCategoryIds.contains(id);
                    return FilterChip(
                      label: Text(category.name),
                      selected: selected,
                      onSelected: (value) {
                        setState(() {
                          if (value) {
                            _selectedCategoryIds.add(id);
                          } else {
                            _selectedCategoryIds.remove(id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show prep item totals'),
                  value: _showItemAggregate,
                  onChanged: (value) => setState(() => _showItemAggregate = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show ready column on LCD'),
                  subtitle: const Text('Pickup is usually handled in Ready Orders.'),
                  value: _showReadyColumn,
                  onChanged: (value) => setState(() => _showReadyColumn = value),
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
                      : Text(_isEditing ? 'Save changes' : 'Create LCD device'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
