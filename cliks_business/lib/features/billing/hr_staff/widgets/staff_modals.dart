import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/hr_staff_models.dart';

typedef HrPayloadSubmit = Future<void> Function(Map<String, dynamic> payload);
typedef HrPerformanceSubmit = Future<void> Function({
  required String employeeId,
  required double rating,
  required String reviewNotes,
  double? kpiScore,
  String? reviewPeriod,
});

const List<String> _kDefaultDepartments = [
  'Operations',
  'Finance & Billing',
  'Logistics & Warehouse',
  'Human Resources',
  'Sales & Retail',
  'Administration',
  'IT & Systems',
];

const List<String> _kDefaultShiftNames = [
  'General Shift (9 AM - 6 PM)',
  'Morning Shift (6 AM - 2 PM)',
  'Evening Shift (2 PM - 10 PM)',
  'Night Shift (10 PM - 6 AM)',
];

// ═══════════════════════════════════════════════════════════════════
// 1. ONBOARD / EDIT STAFF EMPLOYEE DIALOG
// ═══════════════════════════════════════════════════════════════════

class OnboardStaffEmployeeDialog extends StatefulWidget {
  final HrStaffEmployeeModel? existingEmployee;
  final List<String> availableShifts;
  final HrPayloadSubmit onSubmit;
  final Future<void> Function()? onDelete;

  const OnboardStaffEmployeeDialog({
    super.key,
    this.existingEmployee,
    this.availableShifts = const [],
    required this.onSubmit,
    this.onDelete,
  });

  @override
  State<OnboardStaffEmployeeDialog> createState() =>
      _OnboardStaffEmployeeDialogState();
}

class _OnboardStaffEmployeeDialogState
    extends State<OnboardStaffEmployeeDialog> {
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  final _empCodeCtrl = TextEditingController();
  final _designationCtrl = TextEditingController();
  final _joiningDateCtrl = TextEditingController();
  final _paidLeaveCtrl = TextEditingController();
  final _sickLeaveCtrl = TextEditingController();
  final _casualLeaveCtrl = TextEditingController();

  final _salaryCtrl = TextEditingController();
  final _hraCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  final _pfCtrl = TextEditingController();
  final _esiCtrl = TextEditingController();
  final _bankNameCtrl = TextEditingController();
  final _accountCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();

  final _addressCtrl = TextEditingController();
  final _emergencyNameCtrl = TextEditingController();
  final _emergencyPhoneCtrl = TextEditingController();

  String _gender = 'Male';
  String _bloodGroup = 'O+';
  String _department = _kDefaultDepartments.first;
  String _employmentType = 'Full-time';
  String _assignedShift = _kDefaultShiftNames.first;
  String _status = 'active';

  bool _isSubmitting = false;
  String? _errorText;

  bool get _isEdit => widget.existingEmployee != null;

  List<String> get _shiftOptions {
    final merged = <String>{
      ..._kDefaultShiftNames,
      ...widget.availableShifts.where((s) => s.trim().isNotEmpty),
      if (_assignedShift.trim().isNotEmpty) _assignedShift.trim(),
    };
    return merged.toList();
  }

  List<String> get _departmentOptions {
    final merged = <String>{
      ..._kDefaultDepartments,
      if (_department.trim().isNotEmpty) _department.trim(),
    };
    return merged.toList();
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existingEmployee;
    if (e != null) {
      final parts = e.name.trim().split(RegExp(r'\s+'));
      _firstNameCtrl.text = parts.isNotEmpty ? parts.first : '';
      _lastNameCtrl.text =
          parts.length > 1 ? parts.sublist(1).join(' ') : '';
      _dobCtrl.text = e.dob;
      _phoneCtrl.text = e.phone;
      _emailCtrl.text = e.email;
      _empCodeCtrl.text = e.empId;
      _designationCtrl.text = e.designation;
      _joiningDateCtrl.text = e.joiningDate;
      if (e.paidLeaveBalance != null) {
        _paidLeaveCtrl.text = '${e.paidLeaveBalance}';
      }
      if (e.sickLeaveBalance != null) {
        _sickLeaveCtrl.text = '${e.sickLeaveBalance}';
      }
      if (e.casualLeaveBalance != null) {
        _casualLeaveCtrl.text = '${e.casualLeaveBalance}';
      }
      if (e.baseSalary > 0) {
        _salaryCtrl.text = e.baseSalary.toStringAsFixed(0);
      }
      if (e.hra > 0) {
        _hraCtrl.text = e.hra.toStringAsFixed(0);
      }
      _panCtrl.text = e.panNumber;
      _pfCtrl.text = e.pfNumber;
      _esiCtrl.text = e.esiNumber;
      _bankNameCtrl.text = e.bankName;
      _accountCtrl.text = e.bankAccountNumber;
      _ifscCtrl.text = e.ifscCode;
      _addressCtrl.text = e.address;
      _emergencyNameCtrl.text = e.emergencyContactName;
      _emergencyPhoneCtrl.text = e.emergencyContactPhone;

      if (['Male', 'Female', 'Other'].contains(e.gender)) {
        _gender = e.gender;
      }
      if (['O+', 'A+', 'B+', 'AB+', 'O-', 'A-', 'B-', 'AB-']
          .contains(e.bloodGroup)) {
        _bloodGroup = e.bloodGroup;
      }
      if (e.department.isNotEmpty) _department = e.department;
      if (['Full-time', 'Part-time', 'Contract'].contains(e.employmentType)) {
        _employmentType = e.employmentType;
      }
      if (e.shift.isNotEmpty) _assignedShift = e.shift;
      if (e.status.isNotEmpty) _status = e.status.toLowerCase();
    } else {
      _joiningDateCtrl.text = formatLocalYyyyMmDd(DateTime.now());
    }
  }

  @override
  void dispose() {
    // Clear sensitive financial strings before disposing controllers.
    _panCtrl.clear();
    _pfCtrl.clear();
    _esiCtrl.clear();
    _accountCtrl.clear();
    _ifscCtrl.clear();

    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _dobCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _empCodeCtrl.dispose();
    _designationCtrl.dispose();
    _joiningDateCtrl.dispose();
    _paidLeaveCtrl.dispose();
    _sickLeaveCtrl.dispose();
    _casualLeaveCtrl.dispose();
    _salaryCtrl.dispose();
    _hraCtrl.dispose();
    _panCtrl.dispose();
    _pfCtrl.dispose();
    _esiCtrl.dispose();
    _bankNameCtrl.dispose();
    _accountCtrl.dispose();
    _ifscCtrl.dispose();
    _addressCtrl.dispose();
    _emergencyNameCtrl.dispose();
    _emergencyPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController ctrl, {bool allowFuture = false}) async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(ctrl.text.trim()) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) && !allowFuture ? now : initial,
      firstDate: DateTime(1950),
      lastDate: allowFuture ? DateTime(now.year + 5) : now,
    );
    if (picked != null && mounted) {
      ctrl.text = formatLocalYyyyMmDd(picked);
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final first = _firstNameCtrl.text.trim();
    final last = _lastNameCtrl.text.trim();
    final fullName = '$first $last'.trim();
    if (fullName.isEmpty) {
      setState(() => _errorText = 'Please enter employee first name.');
      return;
    }

    final salary = double.tryParse(_salaryCtrl.text.trim()) ?? 0.0;
    final hra = double.tryParse(_hraCtrl.text.trim()) ?? 0.0;
    if (salary < 0 || hra < 0) {
      setState(() => _errorText = 'Salary and HRA cannot be negative.');
      return;
    }

    final pan = _panCtrl.text.trim().toUpperCase();
    if (pan.isNotEmpty && !RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(pan)) {
      setState(
        () => _errorText = 'Invalid PAN format (expected e.g. ABCDE1234F).',
      );
      return;
    }

    final ifsc = _ifscCtrl.text.trim().toUpperCase();
    if (ifsc.isNotEmpty && !RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(ifsc)) {
      setState(
        () => _errorText = 'Invalid IFSC format (expected e.g. SBIN0001234).',
      );
      return;
    }

    final email = _emailCtrl.text.trim();
    if (email.isNotEmpty && !email.contains('@')) {
      setState(() => _errorText = 'Please enter a valid corporate email.');
      return;
    }

    final empCode = _empCodeCtrl.text.trim();
    final roleTitle = _designationCtrl.text.trim();
    final bankAcc = _accountCtrl.text.trim();
    final paidLeave = int.tryParse(_paidLeaveCtrl.text.trim());
    final sickLeave = int.tryParse(_sickLeaveCtrl.text.trim());
    final casualLeave = int.tryParse(_casualLeaveCtrl.text.trim());

    final payload = <String, dynamic>{
      'name': fullName,
      if (empCode.isNotEmpty) 'emp_id': empCode,
      'department': _department,
      if (roleTitle.isNotEmpty) ...{
        'role': roleTitle,
        'designation': roleTitle,
      },
      'employment_type': _employmentType,
      if (email.isNotEmpty) 'email': email,
      if (_phoneCtrl.text.trim().isNotEmpty) 'phone': _phoneCtrl.text.trim(),
      'gender': _gender,
      if (_dobCtrl.text.trim().isNotEmpty) 'dob': _dobCtrl.text.trim(),
      'blood_group': _bloodGroup,
      if (_joiningDateCtrl.text.trim().isNotEmpty)
        'joining_date': _joiningDateCtrl.text.trim(),
      'shift': _assignedShift,
      'base_salary': salary,
      'hra': hra,
      'paid_leave_balance': ?paidLeave,
      'sick_leave_balance': ?sickLeave,
      'casual_leave_balance': ?casualLeave,
      if (_pfCtrl.text.trim().isNotEmpty) 'pf_number': _pfCtrl.text.trim(),
      if (_esiCtrl.text.trim().isNotEmpty) 'esi_number': _esiCtrl.text.trim(),
      if (pan.isNotEmpty) 'pan_number': pan,
      if (bankAcc.isNotEmpty) ...{
        'bank_account': bankAcc,
        'bank_account_number': bankAcc,
      },
      if (ifsc.isNotEmpty) ...{
        'ifsc': ifsc,
        'ifsc_code': ifsc,
      },
      if (_bankNameCtrl.text.trim().isNotEmpty)
        'bank_name': _bankNameCtrl.text.trim(),
      if (_addressCtrl.text.trim().isNotEmpty)
        'address': _addressCtrl.text.trim(),
      if (_emergencyNameCtrl.text.trim().isNotEmpty)
        'emergency_contact_name': _emergencyNameCtrl.text.trim(),
      if (_emergencyPhoneCtrl.text.trim().isNotEmpty)
        'emergency_contact_phone': _emergencyPhoneCtrl.text.trim(),
      'status': _status,
    };

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      await widget.onSubmit(payload);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _confirmDelete() async {
    if (widget.onDelete == null || _isSubmitting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Staff Record'),
        content: Text(
          'Are you sure you want to remove ${widget.existingEmployee?.name ?? 'this employee'} from this business branch?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onDelete!.call();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 860,
          constraints: BoxConstraints(
            maxWidth: 900,
            maxHeight: math.min(820, MediaQuery.of(context).size.height * 0.92),
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 16 : 28,
                  isMobile ? 16 : 20,
                  isMobile ? 16 : 20,
                  isMobile ? 12 : 16,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF065F46),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _isEdit ? LucideIcons.userCog : LucideIcons.userPlus,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isEdit
                            ? 'Edit Employee Profile'
                            : 'Onboard Staff Employee',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _isSubmitting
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
                  padding: EdgeInsets.all(isMobile ? 14 : 24),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isDesktop = constraints.maxWidth > 720;
                      final compactCards = !isDesktop && constraints.maxWidth < 500;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_errorText != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                              child: Text(
                                _errorText!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFDC2626),
                                ),
                              ),
                            ),
                          ],
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildPersonalDetailsCard(false)),
                                const SizedBox(width: 16),
                                Expanded(child: _buildJobDesignationCard(false)),
                              ],
                            )
                          else ...[
                            _buildPersonalDetailsCard(compactCards),
                            const SizedBox(height: 16),
                            _buildJobDesignationCard(compactCards),
                          ],
                          const SizedBox(height: 16),
                          _buildPayrollCard(compactCards),
                          const SizedBox(height: 16),
                          _buildAddressCard(compactCards),
                          const SizedBox(height: 24),
                          _buildActionsFooter(constraints.maxWidth < 460),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionsFooter(bool stackVertically) {
    final submitLabel = _isSubmitting
        ? 'Saving...'
        : (_isEdit ? 'Save Staff Updates' : 'Onboard Staff Employee');

    if (stackVertically) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF14532D),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              submitLabel,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          if (_isEdit && widget.onDelete != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _confirmDelete,
              icon: const Icon(LucideIcons.trash2, size: 15),
              label: const Text('Remove Staff Member'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: const BorderSide(color: Color(0xFFFCA5A5)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFF1F5F9),
              foregroundColor: const Color(0xFF334155),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Cancel',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        if (_isEdit && widget.onDelete != null)
          OutlinedButton.icon(
            onPressed: _isSubmitting ? null : _confirmDelete,
            icon: const Icon(LucideIcons.trash2, size: 15),
            label: const Text('Remove Staff'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
              side: const BorderSide(color: Color(0xFFFCA5A5)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        const Spacer(),
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            backgroundColor: const Color(0xFFF1F5F9),
            foregroundColor: const Color(0xFF334155),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'Cancel',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 12),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF065F46),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isSubmitting) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                submitLabel,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required Widget header,
    required List<Widget> children,
    bool isMobile = false,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildPersonalDetailsCard([bool isMobile = false]) {
    return _buildSectionCard(
      isMobile: isMobile,
      header: const Row(
        children: [
          Icon(LucideIcons.user, size: 15, color: Color(0xFF0F172A)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Personal Details',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      children: [
        Row(
          children: [
            Expanded(child: _buildFormField('First Name *', _firstNameCtrl)),
            const SizedBox(width: 10),
            Expanded(child: _buildFormField('Last Name', _lastNameCtrl)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildFormField(
                'Date of Birth',
                _dobCtrl,
                hintText: 'YYYY-MM-DD',
                trailingIcon: LucideIcons.calendar,
                onTapIcon: () => _pickDate(_dobCtrl),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildDropdownField(
                'Gender',
                _gender,
                const ['Male', 'Female', 'Other'],
                (val) {
                  if (val != null) setState(() => _gender = val);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildDropdownField(
                'Blood Group',
                _bloodGroup,
                const ['O+', 'A+', 'B+', 'AB+', 'O-', 'A-', 'B-', 'AB-'],
                (val) {
                  if (val != null) setState(() => _bloodGroup = val);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildFormField('Phone', _phoneCtrl, isNumeric: true),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildFormField('Corporate Email (BNX / Company Mail)', _emailCtrl),
      ],
    );
  }

  Widget _buildJobDesignationCard([bool isMobile = false]) {
    return _buildSectionCard(
      isMobile: isMobile,
      header: const Row(
        children: [
          Icon(LucideIcons.briefcase, size: 15, color: Color(0xFF0F172A)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Job & Designation',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: _buildFormField(
                'Employee Code (Optional)',
                _empCodeCtrl,
                hintText: 'Auto if blank',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildDropdownField(
                'Status',
                _status,
                const ['active', 'inactive', 'on_leave'],
                (val) {
                  if (val != null) setState(() => _status = val);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildDropdownField(
                'Department',
                _department,
                _departmentOptions,
                (val) {
                  if (val != null) setState(() => _department = val);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildFormField('Designation Title', _designationCtrl),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildDropdownField(
                'Employment Type',
                _employmentType,
                const ['Full-time', 'Part-time', 'Contract'],
                (val) {
                  if (val != null) setState(() => _employmentType = val);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildFormField(
                'Joining Date',
                _joiningDateCtrl,
                hintText: 'YYYY-MM-DD',
                trailingIcon: LucideIcons.calendar,
                onTapIcon: () => _pickDate(_joiningDateCtrl, allowFuture: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildDropdownField(
          'Assigned Shift',
          _assignedShift,
          _shiftOptions,
          (val) {
            if (val != null) setState(() => _assignedShift = val);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildFormField('Paid Leaves', _paidLeaveCtrl, isNumeric: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildFormField('Sick Leaves', _sickLeaveCtrl, isNumeric: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildFormField('Casual Leaves', _casualLeaveCtrl, isNumeric: true),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPayrollCard([bool isMobile = false]) {
    return _buildSectionCard(
      isMobile: isMobile,
      header: const Row(
        children: [
          Icon(LucideIcons.creditCard, size: 15, color: Color(0xFF0F172A)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Payroll & Financial Structure',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      children: [
        if (isMobile) ...[
          Row(
            children: [
              Expanded(
                child: _buildFormField(
                  'Basic Monthly Salary (INR)',
                  _salaryCtrl,
                  isNumeric: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildFormField('HRA (INR)', _hraCtrl, isNumeric: true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildFormField('PAN Number', _panCtrl)),
              const SizedBox(width: 10),
              Expanded(child: _buildFormField('PF Number', _pfCtrl)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildFormField('ESI Number', _esiCtrl)),
              const SizedBox(width: 10),
              Expanded(child: _buildFormField('Bank Name', _bankNameCtrl)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _buildFormField('Bank Account Number', _accountCtrl),
              ),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: _buildFormField('IFSC Code', _ifscCtrl)),
            ],
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: _buildFormField(
                  'Basic Monthly Salary (INR)',
                  _salaryCtrl,
                  isNumeric: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildFormField('HRA (INR)', _hraCtrl, isNumeric: true),
              ),
              const SizedBox(width: 12),
              Expanded(child: _buildFormField('PAN Number', _panCtrl)),
              const SizedBox(width: 12),
              Expanded(child: _buildFormField('PF Number', _pfCtrl)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildFormField('ESI Number', _esiCtrl)),
              const SizedBox(width: 12),
              Expanded(child: _buildFormField('Bank Name', _bankNameCtrl)),
              const SizedBox(width: 12),
              Expanded(
                child: _buildFormField('Bank Account Number', _accountCtrl),
              ),
              const SizedBox(width: 12),
              Expanded(child: _buildFormField('IFSC Code', _ifscCtrl)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildAddressCard([bool isMobile = false]) {
    return _buildSectionCard(
      isMobile: isMobile,
      header: const Row(
        children: [
          Icon(LucideIcons.mapPin, size: 15, color: Color(0xFF0F172A)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Address & Emergency Details',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      children: [
        _buildFormField('Residential Address', _addressCtrl),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildFormField('Emergency Contact Name', _emergencyNameCtrl),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildFormField(
                'Emergency Phone',
                _emergencyPhoneCtrl,
                isNumeric: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// 2. FILE PERFORMANCE APPRAISAL DIALOG
// ═══════════════════════════════════════════════════════════════════

class FileAppraisalReviewDialog extends StatefulWidget {
  final List<HrStaffEmployeeModel> employees;
  final HrStaffEmployeeModel? initialEmployee;
  final HrPerformanceSubmit onSubmit;

  const FileAppraisalReviewDialog({
    super.key,
    required this.employees,
    this.initialEmployee,
    required this.onSubmit,
  });

  @override
  State<FileAppraisalReviewDialog> createState() =>
      _FileAppraisalReviewDialogState();
}

class _FileAppraisalReviewDialogState extends State<FileAppraisalReviewDialog> {
  String _selectedEmployeeId = '';
  final _ratingCtrl = TextEditingController();
  final _kpiCtrl = TextEditingController();
  final _periodCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final target = widget.initialEmployee ??
        (widget.employees.isNotEmpty ? widget.employees.first : null);
    if (target != null) {
      _selectedEmployeeId = target.id;
      if (target.performanceRating != null) {
        _ratingCtrl.text = target.performanceRating!.toStringAsFixed(1);
      }
      if (target.kpiScore != null) {
        _kpiCtrl.text = target.kpiScore!.toStringAsFixed(0);
      }
      if (target.reviewNotes.isNotEmpty) {
        _notesCtrl.text = target.reviewNotes;
      }
    }
    final now = DateTime.now();
    final quarter = ((now.month - 1) ~/ 3) + 1;
    _periodCtrl.text = 'Q$quarter ${now.year}';
  }

  @override
  void dispose() {
    _ratingCtrl.dispose();
    _kpiCtrl.dispose();
    _periodCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (_selectedEmployeeId.isEmpty) {
      setState(() => _errorText = 'Please select an employee.');
      return;
    }
    final rating = double.tryParse(_ratingCtrl.text.trim());
    if (rating == null || rating < 1.0 || rating > 5.0) {
      setState(() => _errorText = 'Rating must be a number between 1.0 and 5.0.');
      return;
    }
    final kpiRaw = _kpiCtrl.text.trim();
    double? kpi;
    if (kpiRaw.isNotEmpty) {
      kpi = double.tryParse(kpiRaw);
      if (kpi == null || kpi < 0 || kpi > 100) {
        setState(() => _errorText = 'KPI score must be between 0 and 100.');
        return;
      }
    }
    final notes = _notesCtrl.text.trim();
    if (notes.isEmpty) {
      setState(() => _errorText = 'Please enter review feedback notes.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit(
        employeeId: _selectedEmployeeId,
        rating: rating,
        reviewNotes: notes,
        kpiScore: kpi,
        reviewPeriod: _periodCtrl.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 490,
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E8FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.star,
                        size: 18,
                        color: Color(0xFF7E22CE),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'File Performance Review',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(15),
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
                const SizedBox(height: 18),
                if (_errorText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Text(
                      _errorText!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
                const Text(
                  'Select Employee',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: widget.employees.isEmpty
                      ? const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'No staff records available',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        )
                      : DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: widget.employees.any(
                                    (e) => e.id == _selectedEmployeeId)
                                ? _selectedEmployeeId
                                : null,
                            hint: const Text('Select Employee'),
                            isExpanded: true,
                            items: widget.employees
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e.id,
                                    child: Text(
                                      '${e.name} (${e.empId})${e.department.isNotEmpty ? ' - ${e.department}' : ''}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() => _selectedEmployeeId = v);
                            },
                          ),
                        ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildFormField(
                        'Appraisal Rating (1.0 - 5.0)',
                        _ratingCtrl,
                        isNumeric: true,
                        hintText: 'e.g. 4.5',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildFormField(
                        'KPI Target Score %',
                        _kpiCtrl,
                        isNumeric: true,
                        hintText: 'e.g. 92',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildFormField(
                  'Review Period',
                  _periodCtrl,
                  hintText: 'e.g. Q4 2026',
                ),
                const SizedBox(height: 14),
                _buildFormField(
                  'Review Feedback / Comments *',
                  _notesCtrl,
                  hintText: 'Key achievements, punctuality, and goals...',
                ),
                const SizedBox(height: 22),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    TextButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed:
                          (_isSubmitting || widget.employees.isEmpty)
                              ? null
                              : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        _isSubmitting
                            ? 'Submitting...'
                            : 'Save Performance Review',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// 3. LODGE STAFF REIMBURSEMENT CLAIM DIALOG
// ═══════════════════════════════════════════════════════════════════

class LodgeStaffClaimDialog extends StatefulWidget {
  final List<HrStaffEmployeeModel> employees;
  final HrPayloadSubmit onSubmit;

  const LodgeStaffClaimDialog({
    super.key,
    required this.employees,
    required this.onSubmit,
  });

  @override
  State<LodgeStaffClaimDialog> createState() => _LodgeStaffClaimDialogState();
}

class _LodgeStaffClaimDialogState extends State<LodgeStaffClaimDialog> {
  String _selectedEmployeeId = '';
  String _selectedCategory = 'Travel';
  final _employeeNameCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  late final TextEditingController _dateCtrl;
  late final TextEditingController _timeCtrl;
  final _amountCtrl = TextEditingController();
  final List<TextEditingController> _receiptCtrls = [TextEditingController()];

  static const _claimCategories = [
    'Travel',
    'Food & Meals',
    'Logistics & Courier',
    'Hotel & Stay',
    'Office Supplies',
    'Fuel',
    'Repairs',
    'Other',
  ];

  bool _isSubmitting = false;
  String? _errorText;

  static const _commonPurposes = [
    'Travel & Taxi Fare',
    'Client Lunch & Refreshment',
    'Courier & Dispatches',
    'Hotel & Stay',
    'Office Supplies',
    'Fuel / Petrol Allowance',
    'Emergency Repairs',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dateCtrl = TextEditingController(text: formatLocalYyyyMmDd(now));
    final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final minuteStr = now.minute.toString().padLeft(2, '0');
    final period = now.hour >= 12 ? 'PM' : 'AM';
    _timeCtrl = TextEditingController(
      text: '${hour12.toString().padLeft(2, '0')}:$minuteStr $period',
    );
    if (widget.employees.isNotEmpty) {
      _selectedEmployeeId = widget.employees.first.id;
      _employeeNameCtrl.text = widget.employees.first.name;
    }
  }

  @override
  void dispose() {
    _employeeNameCtrl.dispose();
    _purposeCtrl.dispose();
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _amountCtrl.dispose();
    for (final c in _receiptCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final empName = _employeeNameCtrl.text.trim();
    final purpose = _purposeCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;

    if (empName.isEmpty) {
      setState(() => _errorText = 'Please select or enter employee name.');
      return;
    }
    if (purpose.isEmpty) {
      setState(() => _errorText = 'Please describe the expense purpose.');
      return;
    }
    if (amount <= 0) {
      setState(() => _errorText = 'Claim amount must be greater than zero.');
      return;
    }

    final receipts = _receiptCtrls
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final empIdVal =
        int.tryParse(_selectedEmployeeId.trim()) ?? _selectedEmployeeId.trim();
    final payload = <String, dynamic>{
      if (_selectedEmployeeId.isNotEmpty) 'employee_id': empIdVal,
      'employee_name': empName,
      'category': _selectedCategory,
      'description': purpose,
      'purpose': purpose,
      'travel_expense': purpose,
      'date': _dateCtrl.text.trim(),
      'time': _timeCtrl.text.trim(),
      'amount': amount,
      'claim_amount': amount,
      'is_claim': 'true',
      if (receipts.isNotEmpty) ...{
        'receipt_url': receipts.first,
        'receipt': receipts.join(', '),
        'receipt_ref': receipts.first,
      },
    };

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit(payload);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Container(
          width: 480,
          constraints: BoxConstraints(
            maxWidth: 500,
            maxHeight: MediaQuery.of(context).size.height * 0.86,
          ),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Staff Reimbursement Claim',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          LucideIcons.x,
                          size: 15,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Submit out-of-pocket business expenses paid by staff to be reviewed and reimbursed.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                if (_errorText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Text(
                      _errorText!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      const Text(
                        'EMPLOYEE PROFILE NAME',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        '${widget.employees.length} Staff Available',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF7E22CE),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (widget.employees.isNotEmpty) ...[
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: widget.employees
                                .any((e) => e.id == _selectedEmployeeId)
                            ? _selectedEmployeeId
                            : null,
                        isExpanded: true,
                        items: widget.employees
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.id,
                                child: Text(
                                  '${e.name} (${e.empId})',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          final found =
                              widget.employees.firstWhere((e) => e.id == v);
                          setState(() {
                            _selectedEmployeeId = found.id;
                            _employeeNameCtrl.text = found.name;
                          });
                        },
                      ),
                    ),
                  ),
                ] else ...[
                  _buildModalField(
                    'Employee Name',
                    _employeeNameCtrl,
                    hint: 'Select or type employee name...',
                  ),
                ],
                const SizedBox(height: 14),
                _buildDropdownField(
                  'Claim Category *',
                  _selectedCategory,
                  _claimCategories,
                  (v) {
                    if (v != null) setState(() => _selectedCategory = v);
                  },
                ),
                const SizedBox(height: 14),
                _buildModalField(
                  'Out-of-pocket Description / Expense Purpose *',
                  _purposeCtrl,
                  hint: 'e.g. Client visit taxi fare, emergency supplies',
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _commonPurposes
                      .map(
                        (s) => InkWell(
                          onTap: () => setState(() => _purposeCtrl.text = s),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              s,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF475569),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildFormField(
                        'Date *',
                        _dateCtrl,
                        trailingIcon: LucideIcons.calendar,
                        onTapIcon: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: now,
                            firstDate: DateTime(now.year - 2),
                            lastDate: now,
                          );
                          if (picked != null && mounted) {
                            _dateCtrl.text = formatLocalYyyyMmDd(picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildFormField(
                        'Time',
                        _timeCtrl,
                        trailingIcon: LucideIcons.clock,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildFormField(
                  'Claim Amount (INR) *',
                  _amountCtrl,
                  isNumeric: true,
                  hintText: 'e.g. 1500',
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < _receiptCtrls.length; i++) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SUPPORTING DOCUMENT / RECEIPT #${i + 1} (OPTIONAL)',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF334155),
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: TextField(
                                  controller: _receiptCtrls[i],
                                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
                                  decoration: const InputDecoration(
                                    hintText: 'e.g. UPI Ref No, Invoice No, Receipt Ref or Document Details',
                                    hintStyle: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () async {
                                final res = await FilePicker.pickFiles(
                                  allowMultiple: false,
                                );
                                if (res != null && res.files.isNotEmpty) {
                                  final fileName = res.files.first.name;
                                  if (fileName.isNotEmpty && mounted) {
                                    setState(() {
                                      _receiptCtrls[i].text = fileName;
                                    });
                                  }
                                }
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: const Icon(
                                  LucideIcons.paperclip,
                                  size: 16,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton(
                  onPressed: () {
                    setState(() => _receiptCtrls.add(TextEditingController()));
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF15803D),
                    side: const BorderSide(color: Color(0xFFBBF7D0)),
                    backgroundColor: const Color(0xFFF0FDF4),
                    minimumSize: const Size(double.infinity, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    '+ Add Another Supporting Document / Proof',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF14532D),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _isSubmitting
                        ? 'Submitting Claim...'
                        : 'Submit Reimbursement Claim',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// 4. EDIT ROSTER & EMPLOYEE LEAVE QUOTA DIALOG
// ═══════════════════════════════════════════════════════════════════

class EditRosterQuotaDialog extends StatefulWidget {
  final HrStaffEmployeeModel employee;
  final List<String> availableShifts;
  final HrPayloadSubmit onSubmit;

  const EditRosterQuotaDialog({
    super.key,
    required this.employee,
    this.availableShifts = const [],
    required this.onSubmit,
  });

  @override
  State<EditRosterQuotaDialog> createState() => _EditRosterQuotaDialogState();
}

class _EditRosterQuotaDialogState extends State<EditRosterQuotaDialog> {
  late String _shift;
  late final TextEditingController _paidCtrl;
  late final TextEditingController _sickCtrl;
  late final TextEditingController _casualCtrl;
  bool _isSubmitting = false;
  String? _errorText;

  List<String> get _shiftOptions {
    final merged = <String>{
      ..._kDefaultShiftNames,
      ...widget.availableShifts.where((s) => s.trim().isNotEmpty),
      if (_shift.trim().isNotEmpty) _shift.trim(),
    };
    return merged.toList();
  }

  @override
  void initState() {
    super.initState();
    _shift = widget.employee.shift.trim().isNotEmpty
        ? widget.employee.shift.trim()
        : _kDefaultShiftNames.first;
    _paidCtrl = TextEditingController(
      text: '${widget.employee.paidLeaveBalance ?? 0}',
    );
    _sickCtrl = TextEditingController(
      text: '${widget.employee.sickLeaveBalance ?? 0}',
    );
    _casualCtrl = TextEditingController(
      text: '${widget.employee.casualLeaveBalance ?? 0}',
    );
  }

  @override
  void dispose() {
    _paidCtrl.dispose();
    _sickCtrl.dispose();
    _casualCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final paid = int.tryParse(_paidCtrl.text.trim()) ?? 0;
    final sick = int.tryParse(_sickCtrl.text.trim()) ?? 0;
    final casual = int.tryParse(_casualCtrl.text.trim()) ?? 0;
    if (paid < 0 || sick < 0 || casual < 0) {
      setState(() => _errorText = 'Leave balances cannot be negative.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit({
        'employee_id': widget.employee.id,
        'shift': _shift,
        'paid_leave_balance': paid,
        'sick_leave_balance': sick,
        'casual_leave_balance': casual,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit Roster — ${widget.employee.name}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 14),
              if (_errorText != null) ...[
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              _buildDropdownField('Assigned Shift', _shift, _shiftOptions, (v) {
                if (v != null) setState(() => _shift = v);
              }),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildFormField('Paid Leaves', _paidCtrl, isNumeric: true),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildFormField('Sick Leaves', _sickCtrl, isNumeric: true),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildFormField('Casual Leaves', _casualCtrl, isNumeric: true),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF14532D),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(_isSubmitting ? 'Saving...' : 'Save Roster'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// 5. DEFAULT POLICY QUOTA DIALOG
// ═══════════════════════════════════════════════════════════════════

class DefaultPolicyQuotaDialog extends StatefulWidget {
  final HrLeavePolicyModel? existingPolicy;
  final Future<void> Function(Map<String, dynamic> payload, String? policyId)
      onSubmit;

  const DefaultPolicyQuotaDialog({
    super.key,
    this.existingPolicy,
    required this.onSubmit,
  });

  @override
  State<DefaultPolicyQuotaDialog> createState() =>
      _DefaultPolicyQuotaDialogState();
}

class _DefaultPolicyQuotaDialogState extends State<DefaultPolicyQuotaDialog> {
  late final TextEditingController _paidCtrl;
  late final TextEditingController _sickCtrl;
  late final TextEditingController _casualCtrl;
  late final TextEditingController _weeklyOffCtrl;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final p = widget.existingPolicy;
    _paidCtrl = TextEditingController(
      text: p != null ? '${p.paidLeaveQuota}' : '',
    );
    _sickCtrl = TextEditingController(
      text: p != null ? '${p.sickLeaveQuota}' : '',
    );
    _casualCtrl = TextEditingController(
      text: p != null ? '${p.casualLeaveQuota}' : '',
    );
    _weeklyOffCtrl = TextEditingController(
      text: p?.weeklyOffDays ?? 'Sunday',
    );
  }

  @override
  void dispose() {
    _paidCtrl.dispose();
    _sickCtrl.dispose();
    _casualCtrl.dispose();
    _weeklyOffCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final paid = int.tryParse(_paidCtrl.text.trim()) ?? 0;
    final sick = int.tryParse(_sickCtrl.text.trim()) ?? 0;
    final casual = int.tryParse(_casualCtrl.text.trim()) ?? 0;
    if (paid < 0 || sick < 0 || casual < 0) {
      setState(() => _errorText = 'Quotas cannot be negative.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit(
        {
          'paid_leave_quota': paid,
          'sick_leave_quota': sick,
          'casual_leave_quota': casual,
          'weekly_off_days': _weeklyOffCtrl.text.trim(),
        },
        widget.existingPolicy?.id,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Default Leave Policy Quota',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 14),
              if (_errorText != null) ...[
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: _buildFormField('Paid Quota', _paidCtrl, isNumeric: true),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildFormField('Sick Quota', _sickCtrl, isNumeric: true),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildFormField('Casual Quota', _casualCtrl, isNumeric: true),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildFormField('Weekly Off Day(s)', _weeklyOffCtrl),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(_isSubmitting ? 'Saving...' : 'Save Quota'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SHARED FORM INPUT HELPERS (borderless InputDecoration inside Container)
// ═══════════════════════════════════════════════════════════════════

Widget _buildModalField(
  String label,
  TextEditingController ctrl, {
  String hint = '',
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
      Container(
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: TextField(
          controller: ctrl,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            filled: false,
            isDense: true,
          ),
        ),
      ),
    ],
  );
}

Widget _buildFormField(
  String label,
  TextEditingController ctrl, {
  bool isNumeric = false,
  String hintText = '',
  IconData? trailingIcon,
  VoidCallback? onTapIcon,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
      const SizedBox(height: 5),
      Container(
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: TextField(
          controller: ctrl,
          keyboardType: isNumeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            filled: false,
            isDense: true,
            suffixIcon: trailingIcon != null
                ? IconButton(
                    icon: Icon(
                      trailingIcon,
                      size: 15,
                      color: const Color(0xFF64748B),
                    ),
                    onPressed: onTapIcon,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  )
                : null,
          ),
        ),
      ),
    ],
  );
}

Widget _buildDropdownField(
  String label,
  String value,
  List<String> options,
  ValueChanged<String?> onChanged,
) {
  final effectiveValue = options.contains(value) ? value : options.first;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
      const SizedBox(height: 5),
      Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: effectiveValue,
            isExpanded: true,
            icon: const Icon(
              LucideIcons.chevronDown,
              size: 15,
              color: Color(0xFF64748B),
            ),
            items: options
                .map(
                  (opt) => DropdownMenuItem(
                    value: opt,
                    child: Text(
                      opt,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
          ),
        ),
      ),
    ],
  );
}
