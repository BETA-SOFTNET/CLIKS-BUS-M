import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/warehouse_models.dart';
import '../providers/warehouses_state_provider.dart';

class WarehouseEditDialog extends ConsumerStatefulWidget {
  final WarehouseFacilityModel warehouse;

  const WarehouseEditDialog({super.key, required this.warehouse});

  @override
  ConsumerState<WarehouseEditDialog> createState() =>
      _WarehouseEditDialogState();
}

class _WarehouseEditDialogState extends ConsumerState<WarehouseEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _pincodeCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late String _facilityType;
  late bool _isActive;

  bool _submitting = false;
  String? _error;

  static const _facilityTypes = [
    'Godown (Bulk Storage)',
    'Distribution Center',
    'Branch Storage',
  ];

  @override
  void initState() {
    super.initState();
    final w = widget.warehouse;
    _nameCtrl = TextEditingController(text: w.name);
    _codeCtrl = TextEditingController(text: w.code);
    _capacityCtrl = TextEditingController(
      text: w.capacity > 0 ? w.capacity.toString() : '',
    );
    _addressCtrl = TextEditingController(
      text: w.address.isNotEmpty ? w.address : w.location,
    );
    _cityCtrl = TextEditingController(text: w.city);
    _stateCtrl = TextEditingController(text: w.state);
    _pincodeCtrl = TextEditingController(text: w.pincode);
    _contactCtrl = TextEditingController(text: w.contactPerson);
    _phoneCtrl = TextEditingController(text: w.phone);
    _emailCtrl = TextEditingController(text: w.email);
    _facilityType = _facilityTypes.contains(w.facilityType)
        ? w.facilityType
        : _facilityTypes.first;
    _isActive = w.isActive;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _capacityCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pincodeCtrl.dispose();
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;

    final code = _codeCtrl.text.trim();
    final duplicates = ref
        .read(warehousesStateProvider)
        .warehouses
        .where((w) => w.id != widget.warehouse.id)
        .any((w) => w.code.trim().toLowerCase() == code.toLowerCase());
    if (duplicates) {
      setState(
        () => _error = 'Warehouse code "$code" is used by another facility.',
      );
      return;
    }

    final capacity = int.tryParse(_capacityCtrl.text.trim()) ?? 0;
    final addr = _addressCtrl.text.trim();
    final city = _cityCtrl.text.trim();
    final st = _stateCtrl.text.trim();
    final pin = _pincodeCtrl.text.trim();
    final composedLocation = [
      addr,
      if (city.isNotEmpty) city,
      if (st.isNotEmpty || pin.isNotEmpty)
        [if (st.isNotEmpty) st, if (pin.isNotEmpty) pin].join(' - '),
    ].join(', ');

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref.read(warehousesStateProvider.notifier).updateWarehouse(
            warehouseId: widget.warehouse.id,
            name: _nameCtrl.text.trim(),
            code: code,
            location: composedLocation.isNotEmpty ? composedLocation : addr,
            capacity: capacity,
            isActive: _isActive,
            facilityType: _facilityType,
            address: addr,
            pincode: pin,
            city: city,
            stateName: st,
            contactPerson: _contactCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Warehouse profile updated successfully.'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 500,
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 740),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 16, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Edit Warehouse Profile',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _submitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          LucideIcons.x,
                          size: 16,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_error != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _buildField(
                          'Warehouse Name *',
                          _nameCtrl,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Warehouse name is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          'Warehouse Code *',
                          _codeCtrl,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Warehouse code is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          'Storage Capacity (Units) *',
                          _capacityCtrl,
                          isNumeric: true,
                          validator: (v) {
                            final n = int.tryParse((v ?? '').trim()) ?? 0;
                            return n <= 0 ? 'Enter capacity > 0' : null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          'Address / Location *',
                          _addressCtrl,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Location is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _buildField('City', _cityCtrl),
                        const SizedBox(height: 12),
                        _buildField('State', _stateCtrl),
                        const SizedBox(height: 12),
                        _buildField(
                          'Pincode',
                          _pincodeCtrl,
                          isNumeric: true,
                          validator: (v) {
                            final t = (v ?? '').trim();
                            if (t.isNotEmpty &&
                                !RegExp(r'^\d{6}$').hasMatch(t)) {
                              return 'Enter 6 digits';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildField('Contact Person', _contactCtrl),
                        const SizedBox(height: 12),
                        _buildField(
                          'Phone',
                          _phoneCtrl,
                          isNumeric: true,
                          validator: (v) {
                            final t = (v ?? '').trim();
                            if (t.isNotEmpty &&
                                !RegExp(r'^\d{10}$').hasMatch(t)) {
                              return 'Enter 10 digits';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          'Email',
                          _emailCtrl,
                          validator: (v) {
                            final t = (v ?? '').trim();
                            if (t.isNotEmpty &&
                                !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                    .hasMatch(t)) {
                              return 'Invalid email';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Active Godown Facility',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          value: _isActive,
                          onChanged: (v) => setState(() => _isActive = v),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: ElevatedButton(
                            onPressed: _submitting ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Save Changes',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(
    String label,
    TextEditingController controller, {
    bool isNumeric = false,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
          inputFormatters:
              isNumeric ? [FilteringTextInputFormatter.digitsOnly] : null,
          validator: validator,
          style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
        ),
      ],
    );
  }
}
