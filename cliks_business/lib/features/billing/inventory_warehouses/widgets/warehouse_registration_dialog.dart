import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/widgets/subscription_access_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../providers/warehouses_state_provider.dart';

class WarehouseRegistrationDialog extends ConsumerStatefulWidget {
  const WarehouseRegistrationDialog({super.key});

  @override
  ConsumerState<WarehouseRegistrationDialog> createState() =>
      _WarehouseRegistrationDialogState();
}

class _WarehouseRegistrationDialogState
    extends ConsumerState<WarehouseRegistrationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  String _facilityType = 'Godown (Bulk Storage)';
  final _capacityCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _managerCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _capacityCtrl.dispose();
    _addressCtrl.dispose();
    _pincodeCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _managerCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;

    final code = _codeCtrl.text.trim();
    final existingCodes = ref
        .read(warehousesStateProvider)
        .warehouses
        .map((w) => w.code.trim().toLowerCase())
        .toSet();
    if (existingCodes.contains(code.toLowerCase())) {
      setState(
        () => _error = 'Warehouse code "$code" already exists in this account.',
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
      await ref.read(warehousesStateProvider.notifier).createWarehouse(
            name: _nameCtrl.text.trim(),
            code: code,
            location: composedLocation.isNotEmpty ? composedLocation : addr,
            capacity: capacity,
            isActive: true,
            facilityType: _facilityType,
            address: addr,
            pincode: pin,
            city: city,
            stateName: st,
            contactPerson: _managerCtrl.text.trim(),
            phone: _mobileCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Warehouse facility registered successfully.'),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } on SubscriptionLimitException catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      await showSubscriptionLimit(context, error);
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
          width: 540,
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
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
                padding: const EdgeInsets.fromLTRB(24, 20, 16, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Register New Warehouse Facility',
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
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                  child: Form(
                    key: _formKey,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final isNarrow = box.maxWidth < 430;
                        return Column(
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
                              const SizedBox(height: 14),
                            ],
                            _twoOrStack(
                              isNarrow,
                              _buildField(
                                'Warehouse Name *',
                                _nameCtrl,
                                'e.g. Beta Godown',
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? 'Warehouse name is required'
                                    : null,
                              ),
                              _buildField(
                                'Warehouse Code *',
                                _codeCtrl,
                                'e.g. WH-BETA-02',
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? 'Warehouse code is required'
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _twoOrStack(
                              isNarrow,
                              _buildFacilityTypeDropdown(),
                              _buildField(
                                'Total Storage Capacity (Units) *',
                                _capacityCtrl,
                                'e.g. 5000',
                                isNumeric: true,
                                validator: (v) {
                                  final n = int.tryParse((v ?? '').trim()) ?? 0;
                                  if (n <= 0) return 'Enter capacity > 0';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(height: 14),
                            _buildField(
                              'Address *',
                              _addressCtrl,
                              'e.g. 63 Nehruji Nagar 4th St',
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Address is required'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            _threeOrStack(
                              isNarrow,
                              _buildField(
                                'Pincode (6 Digits)',
                                _pincodeCtrl,
                                'e.g. 602001',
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
                              _buildField('City', _cityCtrl, 'e.g. Chennai'),
                              _buildField(
                                'State',
                                _stateCtrl,
                                'e.g. Tamil Nadu',
                              ),
                            ),
                            const SizedBox(height: 14),
                            _threeOrStack(
                              isNarrow,
                              _buildField(
                                'Contact Person',
                                _managerCtrl,
                                'Manager name',
                              ),
                              _buildField(
                                'Mobile (10 Digits)',
                                _mobileCtrl,
                                'e.g. 9876543210',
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
                              _buildField(
                                'Contact Email Address',
                                _emailCtrl,
                                'e.g. ops@company.com',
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
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: ElevatedButton(
                                onPressed: _submitting ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF7C3AED),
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
                                        'Register Facility Profile',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        );
                      },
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

  Widget _buildFacilityTypeDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Facility Type',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _facilityType,
          isExpanded: true,
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
          items: const [
            DropdownMenuItem(
              value: 'Godown (Bulk Storage)',
              child: Text('Godown (Bulk Storage)',
                  style: TextStyle(fontSize: 13)),
            ),
            DropdownMenuItem(
              value: 'Distribution Center',
              child:
                  Text('Distribution Center', style: TextStyle(fontSize: 13)),
            ),
            DropdownMenuItem(
              value: 'Branch Storage',
              child: Text('Branch Storage', style: TextStyle(fontSize: 13)),
            ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _facilityType = v);
          },
        ),
      ],
    );
  }

  Widget _twoOrStack(bool isNarrow, Widget a, Widget b) {
    if (isNarrow) {
      return Column(children: [a, const SizedBox(height: 12), b]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
  }

  Widget _threeOrStack(bool isNarrow, Widget a, Widget b, Widget c) {
    if (isNarrow) {
      return Column(
        children: [
          a,
          const SizedBox(height: 12),
          b,
          const SizedBox(height: 12),
          c,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 10),
        Expanded(child: b),
        const SizedBox(width: 10),
        Expanded(child: c),
      ],
    );
  }

  Widget _buildField(
    String label,
    TextEditingController controller,
    String hint, {
    bool isNumeric = false,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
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
