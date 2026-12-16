import 'dart:convert';

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }
  return 0.0;
}

double? _toNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }
  return null;
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9-]'), '');
    return int.tryParse(cleaned) ?? fallback;
  }
  return fallback;
}

int? _toNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9-]'), '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }
  return null;
}

String _toStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  final s = value.toString().trim();
  if (s.isEmpty || s.toLowerCase() == 'null' || s.toLowerCase() == 'undefined') {
    return fallback;
  }
  return s;
}

bool _toBool(dynamic value, [bool fallback = true]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1' || lower == 'yes' || lower == 'active') {
      return true;
    }
    if (lower == 'false' || lower == '0' || lower == 'no' || lower == 'inactive') {
      return false;
    }
  }
  return fallback;
}

/// Formats a [DateTime] in local calendar time as `YYYY-MM-DD`, avoiding UTC
/// date shift bugs for timezones such as IST (+05:30).
String formatLocalYyyyMmDd(DateTime dt) {
  final local = dt.isUtc ? dt.toLocal() : dt;
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Formats numbers in Indian numbering system (`₹1,25,000`).
String formatHrInr(num value) {
  final isNegative = value < 0;
  final rounded = value.abs().round().toString();
  if (rounded.length <= 3) {
    return '${isNegative ? '-' : ''}₹$rounded';
  }
  final lastThree = rounded.substring(rounded.length - 3);
  var remaining = rounded.substring(0, rounded.length - 3);
  final parts = <String>[];
  while (remaining.length > 2) {
    parts.insert(0, remaining.substring(remaining.length - 2));
    remaining = remaining.substring(0, remaining.length - 2);
  }
  if (remaining.isNotEmpty) {
    parts.insert(0, remaining);
  }
  return '${isNegative ? '-' : ''}₹${parts.join(',')},$lastThree';
}

/// Masks sensitive credential strings such as PAN or Bank Account numbers.
String maskSensitiveCredential(String raw, {int visibleTail = 4}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return 'Not provided';
  if (trimmed.length <= visibleTail) return trimmed;
  final hiddenCount = trimmed.length - visibleTail;
  final tail = trimmed.substring(trimmed.length - visibleTail);
  return '${'•' * hiddenCount}$tail';
}

/// Extracts a list of JSON objects from flexible API envelope structures.
List<Map<String, dynamic>> extractHrStaffJsonList(
  dynamic data, [
  List<String> keys = const [
    'employees',
    'staff',
    'staff_list',
    'staffs',
    'users',
    'members',
    'results',
    'claims',
    'reviews',
    'appraisals',
    'shifts',
    'rosters',
    'policies',
    'holidays',
    'logs',
    'attendance',
    'items',
    'records',
    'rows',
    'list',
    'data',
  ],
  int depth = 0,
]) {
  if (depth > 3) return const [];
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  if (data is Map) {
    final map = Map<String, dynamic>.from(data);
    for (final key in keys) {
      final v = map[key];
      if (v is List) {
        final list = v
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (list.isNotEmpty || v.isEmpty) return list;
      }
      if (v is Map) {
        final nested = extractHrStaffJsonList(v, keys, depth + 1);
        if (nested.isNotEmpty) return nested;
      }
    }
    // Fallback: inspect any remaining Map/List values in case backend uses a custom wrapper key.
    for (final entry in map.entries) {
      final v = entry.value;
      if (v is List) {
        final list = v
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (list.isNotEmpty) return list;
      }
      if (v is Map) {
        final nested = extractHrStaffJsonList(v, keys, depth + 1);
        if (nested.isNotEmpty) return nested;
      }
    }
  }
  return const [];
}

Map<String, dynamic> extractHrStaffJsonMap(dynamic data) {
  if (data is Map<String, dynamic>) {
    if (data['data'] is Map<String, dynamic>) {
      return data['data'] as Map<String, dynamic>;
    }
    if (data['item'] is Map<String, dynamic>) {
      return data['item'] as Map<String, dynamic>;
    }
    if (data['employee'] is Map<String, dynamic>) {
      return data['employee'] as Map<String, dynamic>;
    }
    if (data['policy'] is Map<String, dynamic>) {
      return data['policy'] as Map<String, dynamic>;
    }
    return data;
  }
  return const {};
}

enum HrLoadStatus { initial, loading, loaded, error }

class HrSectionState<T> {
  final T data;
  final HrLoadStatus status;
  final String? error;
  final DateTime? lastFetchedAt;
  final bool endpointUnavailable;

  const HrSectionState({
    required this.data,
    this.status = HrLoadStatus.initial,
    this.error,
    this.lastFetchedAt,
    this.endpointUnavailable = false,
  });

  bool get isLoading => status == HrLoadStatus.loading;
  bool get hasError => status == HrLoadStatus.error;
  bool get isLoaded => status == HrLoadStatus.loaded;

  bool isStale([Duration maxAge = const Duration(minutes: 2)]) {
    if (lastFetchedAt == null) return true;
    return DateTime.now().difference(lastFetchedAt!) > maxAge;
  }

  HrSectionState<T> copyWith({
    T? data,
    HrLoadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? lastFetchedAt,
    bool? endpointUnavailable,
  }) {
    return HrSectionState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
      endpointUnavailable: endpointUnavailable ?? this.endpointUnavailable,
    );
  }
}

class HrStaffEmployeeModel {
  final String id;
  final String empId;
  final String name;
  final String designation;
  final String department;
  final String email;
  final String phone;
  final String gender;
  final String dob;
  final String bloodGroup;
  final String joiningDate;
  final String shift;
  final String employmentType;
  final double baseSalary;
  final double hra;
  final double bonus;
  final double? bonusPercent;
  final String pfNumber;
  final String esiNumber;
  final String panNumber;
  final String bankAccountNumber;
  final String ifscCode;
  final String bankName;
  final String address;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final int? paidLeaveBalance;
  final int? sickLeaveBalance;
  final int? casualLeaveBalance;
  final double? performanceRating;
  final double? kpiScore;
  final String reviewNotes;
  final String lastReviewDate;
  final String status;
  final String branchId;
  final String createdAt;
  final String updatedAt;

  const HrStaffEmployeeModel({
    required this.id,
    required this.empId,
    required this.name,
    this.designation = '',
    this.department = '',
    this.email = '',
    this.phone = '',
    this.gender = '',
    this.dob = '',
    this.bloodGroup = '',
    this.joiningDate = '',
    this.shift = '',
    this.employmentType = '',
    this.baseSalary = 0.0,
    this.hra = 0.0,
    this.bonus = 0.0,
    this.bonusPercent,
    this.pfNumber = '',
    this.esiNumber = '',
    this.panNumber = '',
    this.bankAccountNumber = '',
    this.ifscCode = '',
    this.bankName = '',
    this.address = '',
    this.emergencyContactName = '',
    this.emergencyContactPhone = '',
    this.paidLeaveBalance,
    this.sickLeaveBalance,
    this.casualLeaveBalance,
    this.performanceRating,
    this.kpiScore,
    this.reviewNotes = '',
    this.lastReviewDate = '',
    this.status = 'active',
    this.branchId = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  factory HrStaffEmployeeModel.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> decodeMap(dynamic raw) {
      if (raw is Map<String, dynamic>) return raw;
      if (raw is Map) return Map<String, dynamic>.from(raw);
      if (raw is String && raw.trim().startsWith('{')) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }
      return const <String, dynamic>{};
    }

    final payrollMap = decodeMap(json['payroll']);
    final bankMap = decodeMap(json['bank'] ?? json['bank_details']);
    final leaveMap = decodeMap(json['leave_balance'] ?? json['leaves']);
    final emergencyMap = decodeMap(json['emergency_contact']);
    final addrMap = decodeMap(json['address']);
    final shiftMap = decodeMap(json['shift']);

    final rawId = _toStr(json['id'] ?? json['_id']);
    final explicitCode = _toStr(
      json['emp_id'] ??
          json['empId'] ??
          json['employee_code'] ??
          json['employeeCode'] ??
          json['staff_code'] ??
          json['code'] ??
          addrMap['employee_code'],
    );
    final code = explicitCode.isNotEmpty
        ? explicitCode
        : (int.tryParse(rawId) != null
            ? 'CLK-${rawId.padLeft(4, '0')}'
            : rawId);

    final statusStr = _toStr(
      json['status'],
      _toBool(json['is_active'] ?? json['isActive'], true) ? 'active' : 'inactive',
    );

    final combinedName = [
      _toStr(json['first_name'] ?? json['firstName']),
      _toStr(json['last_name'] ?? json['lastName']),
    ].where((s) => s.isNotEmpty).join(' ');

    final addressDisplay = addrMap.isNotEmpty
        ? [
            _toStr(addrMap['line1']),
            _toStr(addrMap['city'] ?? json['city']),
            _toStr(addrMap['state'] ?? json['state']),
            _toStr(addrMap['pincode'] ?? json['pincode']),
          ].where((s) => s.isNotEmpty).join(', ')
        : _toStr(
            json['address'] ??
                json['residential_address'] ??
                json['residentialAddress'],
          );

    final shiftDisplay = shiftMap.isNotEmpty
        ? _toStr(shiftMap['shift_name'] ?? shiftMap['shift'])
        : _toStr(
            json['shift_name'] ??
                addrMap['shift_name'] ??
                json['shift'] ??
                json['assigned_shift'],
          );

    return HrStaffEmployeeModel(
      id: rawId.isNotEmpty ? rawId : code,
      empId: code,
      name: _toStr(
        json['name'] ??
            json['full_name'] ??
            json['fullName'] ??
            json['employee_name'] ??
            (combinedName.isNotEmpty ? combinedName : null),
        'Unnamed Staff',
      ),
      designation: _toStr(
        json['designation'] ??
            addrMap['designation_name'] ??
            json['role'] ??
            json['job_title'],
      ),
      department: _toStr(json['department'] ?? json['dept']),
      email: _toStr(json['email']),
      phone: _toStr(json['phone'] ?? json['mobile'] ?? json['contact_number']),
      gender: _toStr(json['gender'] ?? addrMap['gender']),
      dob: _toStr(
        json['dob'] ??
            json['date_of_birth'] ??
            json['dateOfBirth'] ??
            addrMap['date_of_birth'],
      ),
      bloodGroup: _toStr(
        json['blood_group'] ?? json['bloodGroup'] ?? addrMap['blood_group'],
      ),
      joiningDate: _toStr(
        json['joining_date'] ??
            json['joiningDate'] ??
            json['date_of_joining'] ??
            json['joined_at'] ??
            json['hire_date'] ??
            addrMap['joining_date'],
      ),
      shift: shiftDisplay,
      employmentType: _toStr(
        json['employment_type'] ??
            json['employmentType'] ??
            addrMap['employment_type'],
      ),
      baseSalary: _toDouble(
        json['base_salary'] ??
            json['baseSalary'] ??
            json['basic_salary'] ??
            json['basic_pay'] ??
            json['salary'] ??
            payrollMap['base_salary'] ??
            payrollMap['basic_pay'],
      ),
      hra: _toDouble(
        json['hra'] ??
            json['hra_allowance'] ??
            json['hraAllowance'] ??
            payrollMap['hra'],
      ),
      bonus: _toDouble(
        json['bonus'] ??
            json['bonus_amount'] ??
            json['bonusAmount'] ??
            json['annual_bonus'] ??
            addrMap['annual_bonus'] ??
            payrollMap['bonus'],
      ),
      bonusPercent: _toNullableDouble(
        json['bonus_percent'] ??
            json['bonusPercent'] ??
            json['annual_bonus_pct'] ??
            addrMap['annual_bonus_pct'] ??
            payrollMap['bonus_percent'],
      ),
      pfNumber: _toStr(
        json['pf_number'] ??
            json['pfNumber'] ??
            json['uan_number'] ??
            addrMap['pf_number'] ??
            payrollMap['pf_number'],
      ),
      esiNumber: _toStr(
        json['esi_number'] ??
            json['esiNumber'] ??
            json['esi_ip_number'] ??
            addrMap['esi_number'] ??
            payrollMap['esi_number'],
      ),
      panNumber: _toStr(
        json['pan_number'] ??
            json['panNumber'] ??
            json['pan'] ??
            addrMap['pan_number'] ??
            payrollMap['pan_number'],
      ),
      bankAccountNumber: _toStr(
        json['bank_account_number'] ??
            json['bankAccountNumber'] ??
            json['bank_account'] ??
            json['account_number'] ??
            bankMap['account_number'],
      ),
      ifscCode: _toStr(
        json['ifsc_code'] ??
            json['ifscCode'] ??
            json['ifsc'] ??
            bankMap['ifsc_code'] ??
            bankMap['ifsc'],
      ),
      bankName: _toStr(
        json['bank_name'] ?? json['bankName'] ?? bankMap['bank_name'],
      ),
      address: addressDisplay,
      emergencyContactName: _toStr(
        json['emergency_contact_name'] ??
            json['emergencyContactName'] ??
            emergencyMap['name'],
      ),
      emergencyContactPhone: _toStr(
        json['emergency_contact_phone'] ??
            json['emergencyContactPhone'] ??
            json['emergency_phone'] ??
            emergencyMap['phone'],
      ),
      paidLeaveBalance: _toNullableInt(
        json['paid_leave_balance'] ??
            json['paidLeaveBalance'] ??
            json['paid_leaves'] ??
            leaveMap['paid'] ??
            (leaveMap.isEmpty ? (json['leave_balance'] ?? addrMap['leave_balance']) : null),
      ),
      sickLeaveBalance: _toNullableInt(
        json['sick_leave_balance'] ??
            json['sickLeaveBalance'] ??
            json['sick_leaves'] ??
            leaveMap['sick'],
      ),
      casualLeaveBalance: _toNullableInt(
        json['casual_leave_balance'] ??
            json['casualLeaveBalance'] ??
            json['casual_leaves'] ??
            leaveMap['casual'],
      ),
      performanceRating: _toNullableDouble(
        json['performance_rating'] ??
            json['performanceRating'] ??
            json['rating'] ??
            json['appraisal_rating'] ??
            addrMap['performance_rating'],
      ),
      kpiScore: _toNullableDouble(
        json['kpi_score'] ??
            json['kpiScore'] ??
            json['kpi'] ??
            json['target_score'] ??
            addrMap['target_score'],
      ),
      reviewNotes: _toStr(
        json['review_notes'] ?? json['reviewNotes'] ?? json['appraisal_notes'],
      ),
      lastReviewDate: _toStr(
        json['last_review_date'] ?? json['lastReviewDate'] ?? json['reviewed_at'],
      ),
      status: statusStr,
      branchId: _toStr(json['branch_id'] ?? json['branchId']),
      createdAt: _toStr(json['created_at'] ?? json['createdAt']),
      updatedAt: _toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }

  HrStaffEmployeeModel copyWith({
    String? id,
    String? empId,
    String? name,
    String? designation,
    String? department,
    String? email,
    String? phone,
    String? gender,
    String? dob,
    String? bloodGroup,
    String? joiningDate,
    String? shift,
    String? employmentType,
    double? baseSalary,
    double? hra,
    double? bonus,
    double? bonusPercent,
    String? pfNumber,
    String? esiNumber,
    String? panNumber,
    String? bankAccountNumber,
    String? ifscCode,
    String? bankName,
    String? address,
    String? emergencyContactName,
    String? emergencyContactPhone,
    int? paidLeaveBalance,
    int? sickLeaveBalance,
    int? casualLeaveBalance,
    double? performanceRating,
    double? kpiScore,
    String? reviewNotes,
    String? lastReviewDate,
    String? status,
    String? branchId,
  }) {
    return HrStaffEmployeeModel(
      id: id ?? this.id,
      empId: empId ?? this.empId,
      name: name ?? this.name,
      designation: designation ?? this.designation,
      department: department ?? this.department,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      dob: dob ?? this.dob,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      joiningDate: joiningDate ?? this.joiningDate,
      shift: shift ?? this.shift,
      employmentType: employmentType ?? this.employmentType,
      baseSalary: baseSalary ?? this.baseSalary,
      hra: hra ?? this.hra,
      bonus: bonus ?? this.bonus,
      bonusPercent: bonusPercent ?? this.bonusPercent,
      pfNumber: pfNumber ?? this.pfNumber,
      esiNumber: esiNumber ?? this.esiNumber,
      panNumber: panNumber ?? this.panNumber,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      ifscCode: ifscCode ?? this.ifscCode,
      bankName: bankName ?? this.bankName,
      address: address ?? this.address,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      emergencyContactPhone:
          emergencyContactPhone ?? this.emergencyContactPhone,
      paidLeaveBalance: paidLeaveBalance ?? this.paidLeaveBalance,
      sickLeaveBalance: sickLeaveBalance ?? this.sickLeaveBalance,
      casualLeaveBalance: casualLeaveBalance ?? this.casualLeaveBalance,
      performanceRating: performanceRating ?? this.performanceRating,
      kpiScore: kpiScore ?? this.kpiScore,
      reviewNotes: reviewNotes ?? this.reviewNotes,
      lastReviewDate: lastReviewDate ?? this.lastReviewDate,
      status: status ?? this.status,
      branchId: branchId ?? this.branchId,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  String get displayDesignation =>
      designation.isNotEmpty ? designation : 'Role not specified';
  String get displayDepartment =>
      department.isNotEmpty ? department : 'Unassigned';
  String get displayPhone => phone.isNotEmpty ? phone : 'Not provided';
  String get displayEmail => email.isNotEmpty ? email : 'Not provided';
  String get displayGender => gender.isNotEmpty ? gender : 'Not provided';
  String get displayDob => dob.isNotEmpty ? dob : 'Not provided';
  String get displayBloodGroup => bloodGroup.isNotEmpty ? bloodGroup : 'N/A';
  String get displayJoiningDate =>
      joiningDate.isNotEmpty ? joiningDate : 'Not provided';
  String get displayShift => shift.isNotEmpty ? shift : 'Unassigned';
  String get displayAddress => address.isNotEmpty ? address : 'Not provided';

  bool get isActive {
    final lower = status.trim().toLowerCase();
    return lower != 'inactive' &&
        lower != 'terminated' &&
        lower != 'deleted' &&
        lower != 'archived';
  }

  bool get hasSalary => baseSalary > 0 || hra > 0;
  bool get hasPerformanceRating =>
      performanceRating != null && performanceRating! > 0;
  bool get hasLeaveBalance =>
      paidLeaveBalance != null ||
      sickLeaveBalance != null ||
      casualLeaveBalance != null;

  int get totalLeaveDays =>
      (paidLeaveBalance ?? 0) +
      (sickLeaveBalance ?? 0) +
      (casualLeaveBalance ?? 0);

  String get maskedPan => maskSensitiveCredential(panNumber, visibleTail: 4);
  String get maskedBankAccount =>
      maskSensitiveCredential(bankAccountNumber, visibleTail: 4);

  /// Year extracted safely from `joiningDate` for quick filtering.
  int? get joiningYear {
    if (joiningDate.isEmpty) return null;
    final iso = DateTime.tryParse(joiningDate);
    if (iso != null) return iso.year;
    final match = RegExp(r'\b(19|20)\d{2}\b').firstMatch(joiningDate);
    if (match != null) return int.tryParse(match.group(0)!);
    return null;
  }

  /// Payload for `POST /staffing/employees` or `PUT /staffing/employees/:id`.
  Map<String, dynamic> toApiPayload({String? branchId}) {
    final map = <String, dynamic>{
      if (empId.isNotEmpty) 'emp_id': empId,
      'name': name,
      if (designation.isNotEmpty) ...{
        'role': designation,
        'designation': designation,
      },
      if (department.isNotEmpty) 'department': department,
      if (email.isNotEmpty) 'email': email,
      if (phone.isNotEmpty) 'phone': phone,
      if (gender.isNotEmpty) 'gender': gender,
      if (dob.isNotEmpty) 'dob': dob,
      if (bloodGroup.isNotEmpty) 'blood_group': bloodGroup,
      if (joiningDate.isNotEmpty) 'joining_date': joiningDate,
      if (shift.isNotEmpty) 'shift': shift,
      if (employmentType.isNotEmpty) 'employment_type': employmentType,
      'base_salary': baseSalary,
      'hra': hra,
      if (bonus > 0) 'bonus': bonus,
      if (bonusPercent != null) 'bonus_percent': bonusPercent,
      if (pfNumber.isNotEmpty) 'pf_number': pfNumber,
      if (esiNumber.isNotEmpty) 'esi_number': esiNumber,
      if (panNumber.isNotEmpty) 'pan_number': panNumber,
      if (bankAccountNumber.isNotEmpty) ...{
        'bank_account': bankAccountNumber,
        'bank_account_number': bankAccountNumber,
      },
      if (ifscCode.isNotEmpty) ...{
        'ifsc': ifscCode,
        'ifsc_code': ifscCode,
      },
      if (bankName.isNotEmpty) 'bank_name': bankName,
      if (address.isNotEmpty) 'address': address,
      if (emergencyContactName.isNotEmpty)
        'emergency_contact_name': emergencyContactName,
      if (emergencyContactPhone.isNotEmpty)
        'emergency_contact_phone': emergencyContactPhone,
      if (paidLeaveBalance != null) 'paid_leave_balance': paidLeaveBalance,
      if (sickLeaveBalance != null) 'sick_leave_balance': sickLeaveBalance,
      if (casualLeaveBalance != null)
        'casual_leave_balance': casualLeaveBalance,
      if (performanceRating != null) 'performance_rating': performanceRating,
      if (kpiScore != null) 'kpi_score': kpiScore,
      if (reviewNotes.isNotEmpty) 'review_notes': reviewNotes,
      if (status.isNotEmpty) 'status': status,
      if (branchId != null && branchId.isNotEmpty && branchId != 'All Showrooms')
        'branch_id': branchId,
    };
    return map;
  }
}

class HrStaffShiftModel {
  final String id;
  final String name;
  final String startTime;
  final String endTime;
  final String description;

  const HrStaffShiftModel({
    required this.id,
    required this.name,
    this.startTime = '',
    this.endTime = '',
    this.description = '',
  });

  factory HrStaffShiftModel.fromJson(Map<String, dynamic> json) {
    final nameStr = _toStr(json['name'] ?? json['shift_name'] ?? json['title']);
    return HrStaffShiftModel(
      id: _toStr(json['id'] ?? json['_id'], nameStr),
      name: nameStr,
      startTime: _toStr(json['start_time'] ?? json['startTime']),
      endTime: _toStr(json['end_time'] ?? json['endTime']),
      description: _toStr(json['description']),
    );
  }
}

class HrLeavePolicyModel {
  final String id;
  final String name;
  final int paidLeaveQuota;
  final int sickLeaveQuota;
  final int casualLeaveQuota;
  final String weeklyOffDays;
  final double? bonusPercent;

  const HrLeavePolicyModel({
    this.id = '',
    this.name = 'Default Leave Policy',
    this.paidLeaveQuota = 0,
    this.sickLeaveQuota = 0,
    this.casualLeaveQuota = 0,
    this.weeklyOffDays = '',
    this.bonusPercent,
  });

  factory HrLeavePolicyModel.fromJson(Map<String, dynamic> json) {
    return HrLeavePolicyModel(
      id: _toStr(json['id'] ?? json['_id']),
      name: _toStr(json['name'] ?? json['policy_name'], 'Leave Policy'),
      paidLeaveQuota: _toInt(
        json['paid_leave_quota'] ??
            json['paidLeaveQuota'] ??
            json['paid_leaves'] ??
            json['annual_paid_leaves'],
      ),
      sickLeaveQuota: _toInt(
        json['sick_leave_quota'] ??
            json['sickLeaveQuota'] ??
            json['sick_leaves'],
      ),
      casualLeaveQuota: _toInt(
        json['casual_leave_quota'] ??
            json['casualLeaveQuota'] ??
            json['casual_leaves'],
      ),
      weeklyOffDays: _toStr(
        json['weekly_off_days'] ??
            json['weeklyOffDays'] ??
            json['weekly_off'],
      ),
      bonusPercent: _toNullableDouble(
        json['bonus_percent'] ?? json['bonusPercent'] ?? json['bonus_rate'],
      ),
    );
  }
}

class HrStaffRosterEntry {
  final String id;
  final String employeeId;
  final String employeeName;
  final String empCode;
  final String shift;
  final int? paidBalance;
  final int? sickBalance;
  final int? casualBalance;
  final double? bonusAmount;
  final double? bonusPercent;
  final String weeklyOff;

  const HrStaffRosterEntry({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    this.empCode = '',
    this.shift = '',
    this.paidBalance,
    this.sickBalance,
    this.casualBalance,
    this.bonusAmount,
    this.bonusPercent,
    this.weeklyOff = '',
  });

  factory HrStaffRosterEntry.fromJson(Map<String, dynamic> json) {
    final empObj = json['employee'] is Map<String, dynamic>
        ? json['employee'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return HrStaffRosterEntry(
      id: _toStr(json['id'] ?? json['_id']),
      employeeId: _toStr(
        json['employee_id'] ?? json['employeeId'] ?? empObj['id'],
      ),
      employeeName: _toStr(
        json['employee_name'] ?? json['employeeName'] ?? empObj['name'],
        'Employee',
      ),
      empCode: _toStr(
        json['emp_id'] ?? json['emp_code'] ?? empObj['emp_id'],
      ),
      shift: _toStr(json['shift'] ?? json['shift_name'] ?? json['assigned_shift']),
      paidBalance: _toNullableInt(
        json['paid_leave_balance'] ?? json['paid_leaves'] ?? json['paid'],
      ),
      sickBalance: _toNullableInt(
        json['sick_leave_balance'] ?? json['sick_leaves'] ?? json['sick'],
      ),
      casualBalance: _toNullableInt(
        json['casual_leave_balance'] ?? json['casual_leaves'] ?? json['casual'],
      ),
      bonusAmount: _toNullableDouble(json['bonus'] ?? json['bonus_amount']),
      bonusPercent: _toNullableDouble(json['bonus_percent'] ?? json['bonusPercent']),
      weeklyOff: _toStr(json['weekly_off'] ?? json['weeklyOff']),
    );
  }
}

class HrPerformanceReviewModel {
  final String id;
  final String employeeId;
  final String employeeName;
  final String empCode;
  final double rating;
  final double? kpiScore;
  final String reviewNotes;
  final String reviewPeriod;
  final String reviewerName;
  final String reviewDate;

  const HrPerformanceReviewModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    this.empCode = '',
    required this.rating,
    this.kpiScore,
    this.reviewNotes = '',
    this.reviewPeriod = '',
    this.reviewerName = '',
    this.reviewDate = '',
  });

  factory HrPerformanceReviewModel.fromJson(Map<String, dynamic> json) {
    final empObj = json['employee'] is Map<String, dynamic>
        ? json['employee'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return HrPerformanceReviewModel(
      id: _toStr(json['id'] ?? json['_id']),
      employeeId: _toStr(
        json['employee_id'] ?? json['employeeId'] ?? empObj['id'],
      ),
      employeeName: _toStr(
        json['employee_name'] ?? json['employeeName'] ?? empObj['name'],
        'Employee',
      ),
      empCode: _toStr(json['emp_id'] ?? empObj['emp_id']),
      rating: _toDouble(
        json['rating'] ?? json['performance_rating'] ?? json['score'],
      ),
      kpiScore: _toNullableDouble(json['kpi_score'] ?? json['kpiScore']),
      reviewNotes: _toStr(
        json['review_notes'] ?? json['notes'] ?? json['comments'],
      ),
      reviewPeriod: _toStr(json['review_period'] ?? json['cycle']),
      reviewerName: _toStr(json['reviewer_name'] ?? json['reviewed_by']),
      reviewDate: _toStr(
        json['review_date'] ?? json['created_at'] ?? json['updated_at'],
      ),
    );
  }
}

class HrStaffClaimModel {
  final String id;
  final String claimId;
  final String employeeId;
  final String employeeName;
  final String category;
  final String description;
  final String date;
  final String time;
  final double amount;
  final String receipt;
  final String status;
  final String rejectionReason;
  final String paymentMode;

  const HrStaffClaimModel({
    required this.id,
    required this.claimId,
    required this.employeeId,
    required this.employeeName,
    this.category = '',
    required this.description,
    required this.date,
    required this.time,
    required this.amount,
    required this.receipt,
    required this.status,
    this.rejectionReason = '',
    this.paymentMode = '',
  });

  factory HrStaffClaimModel.fromJson(Map<String, dynamic> json) {
    final idStr = _toStr(json['id'] ?? json['_id']);
    final empObj = json['employee'];
    final empName = empObj is Map<String, dynamic>
        ? _toStr(empObj['name'] ?? empObj['full_name'], 'Employee')
        : _toStr(
            json['employee_name'] ?? json['employeeName'] ?? json['employee'],
            'Employee',
          );
    final empId = _toStr(
      json['employee_id'] ??
          json['employeeId'] ??
          json['employee_code'] ??
          (empObj is Map ? empObj['id'] : null),
    );
    return HrStaffClaimModel(
      id: idStr,
      claimId: _toStr(json['claim_id'] ?? json['claimId'], idStr),
      employeeId: empId,
      employeeName: empName,
      category: _toStr(
        json['category'] ?? json['category_name'] ?? json['travel_expense'],
      ),
      description: _toStr(
        json['description'] ??
            json['purpose'] ??
            json['title'] ??
            json['travel_expense'] ??
            json['notes'],
      ),
      date: _toStr(json['date'] ?? json['lodge_date'] ?? json['created_at']),
      time: _toStr(json['time']),
      amount: _toDouble(json['amount'] ?? json['claim_amount']),
      receipt: _toStr(
        json['receipt_url'] ??
            json['receipt'] ??
            json['supporting_documents'] ??
            json['receipt_ref'] ??
            json['proof_file_name'],
      ),
      status: _toStr(
        json['status'] ?? json['reimbursement_status'],
        'PENDING',
      ).toUpperCase(),
      rejectionReason: _toStr(
        json['rejection_reason'] ?? json['reason'] ?? json['reject_reason'],
      ),
      paymentMode: _toStr(json['payment_mode'] ?? json['paymentMode']),
    );
  }

  bool get isPending {
    final s = status.toUpperCase();
    return s.contains('PENDING') || s == 'UNDER REVIEW' || s == 'SUBMITTED';
  }

  bool get isApproved => status.toUpperCase() == 'APPROVED';
  bool get isRejected => status.toUpperCase() == 'REJECTED';
  bool get isPaid => status.toUpperCase() == 'PAID' || status.toUpperCase() == 'SETTLED';
}

class HrAttendanceLogModel {
  final String id;
  final String employeeId;
  final String employeeName;
  final String date;
  final String punchIn;
  final String punchOut;
  final String status;

  const HrAttendanceLogModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.date,
    this.punchIn = '',
    this.punchOut = '',
    this.status = '',
  });

  factory HrAttendanceLogModel.fromJson(Map<String, dynamic> json) {
    final empObj = json['employee'] is Map<String, dynamic>
        ? json['employee'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return HrAttendanceLogModel(
      id: _toStr(json['id'] ?? json['_id']),
      employeeId: _toStr(
        json['employee_id'] ?? json['employeeId'] ?? empObj['id'],
      ),
      employeeName: _toStr(
        json['employee_name'] ?? json['employeeName'] ?? empObj['name'],
      ),
      date: _toStr(json['date'] ?? json['log_date']),
      punchIn: _toStr(json['punch_in'] ?? json['check_in']),
      punchOut: _toStr(json['punch_out'] ?? json['check_out']),
      status: _toStr(json['status']),
    );
  }
}

class HrHolidayModel {
  final String id;
  final String date;
  final String name;
  final String type;

  const HrHolidayModel({
    required this.id,
    required this.date,
    required this.name,
    this.type = 'Public Holiday',
  });

  factory HrHolidayModel.fromJson(Map<String, dynamic> json) {
    return HrHolidayModel(
      id: _toStr(json['id'] ?? json['_id']),
      date: _toStr(json['date'] ?? json['holiday_date']),
      name: _toStr(json['name'] ?? json['title'] ?? json['occasion']),
      type: _toStr(json['type'] ?? json['category'], 'Public Holiday'),
    );
  }
}

class HrStaffSummaryModel {
  final int activeHeadcount;
  final double monthlyBasicPayroll;
  final double? averageRating;
  final int ratedStaffCount;
  final int assignedShiftsCount;
  final int uniqueShiftTypesCount;

  const HrStaffSummaryModel({
    this.activeHeadcount = 0,
    this.monthlyBasicPayroll = 0.0,
    this.averageRating,
    this.ratedStaffCount = 0,
    this.assignedShiftsCount = 0,
    this.uniqueShiftTypesCount = 0,
  });

  factory HrStaffSummaryModel.fromEmployees(List<HrStaffEmployeeModel> list) {
    if (list.isEmpty) return const HrStaffSummaryModel();
    final active = list.where((e) => e.isActive).toList();
    final totalBasic = active.fold<double>(0.0, (s, e) => s + e.baseSalary);
    final rated = active
        .where((e) => e.hasPerformanceRating)
        .map((e) => e.performanceRating!)
        .toList();
    final avgRating = rated.isEmpty
        ? null
        : rated.reduce((a, b) => a + b) / rated.length;
    final assignedShifts = active.where((e) => e.shift.trim().isNotEmpty).toList();
    final uniqueShifts = assignedShifts.map((e) => e.shift.trim()).toSet();

    return HrStaffSummaryModel(
      activeHeadcount: active.length,
      monthlyBasicPayroll: totalBasic,
      averageRating: avgRating,
      ratedStaffCount: rated.length,
      assignedShiftsCount: assignedShifts.length,
      uniqueShiftTypesCount: uniqueShifts.length,
    );
  }
}

String _csvEscape(String value) {
  var safe = value.replaceAll('\r', ' ').replaceAll('\n', ' ');
  // Guard against spreadsheet formula injection.
  if (safe.isNotEmpty &&
      (safe.startsWith('=') ||
          safe.startsWith('+') ||
          safe.startsWith('-') ||
          safe.startsWith('@'))) {
    safe = "'$safe";
  }
  final escaped = safe.replaceAll('"', '""');
  return '"$escaped"';
}

/// Exports staff directory to CSV while deliberately excluding sensitive
/// personal tax/banking identifiers (PAN, PF, ESI, Bank Account numbers).
String buildHrStaffCsv(List<HrStaffEmployeeModel> employees) {
  final buffer = StringBuffer();
  buffer.writeln(
    'Emp ID,Name,Department,Designation,Phone,Email,Joining Date,Assigned Shift,Base Salary (INR),HRA (INR),Performance Rating,Status',
  );
  for (final e in employees) {
    final cols = <String>[
      _csvEscape(e.empId),
      _csvEscape(e.name),
      _csvEscape(e.displayDepartment),
      _csvEscape(e.displayDesignation),
      _csvEscape(e.displayPhone),
      _csvEscape(e.displayEmail),
      _csvEscape(e.displayJoiningDate),
      _csvEscape(e.displayShift),
      _csvEscape(e.baseSalary.toStringAsFixed(0)),
      _csvEscape(e.hra.toStringAsFixed(0)),
      _csvEscape(
        e.hasPerformanceRating
            ? e.performanceRating!.toStringAsFixed(1)
            : 'Unrated',
      ),
      _csvEscape(e.status),
    ];
    buffer.writeln(cols.join(','));
  }
  return buffer.toString();
}

/// Returns a redacted representation for safe debug logging (never logs PII/secrets).
String redactPayloadSummary(Map<String, dynamic> body) {
  const sensitiveKeys = {
    'pan',
    'pan_number',
    'panNumber',
    'pf_number',
    'pfNumber',
    'esi_number',
    'esiNumber',
    'bank_account_number',
    'bankAccountNumber',
    'bank_account',
    'account_number',
    'ifsc_code',
    'ifscCode',
    'token',
    'password',
  };
  final safe = <String, dynamic>{};
  for (final entry in body.entries) {
    if (sensitiveKeys.contains(entry.key)) {
      safe[entry.key] = '[REDACTED]';
    } else {
      safe[entry.key] = entry.value;
    }
  }
  return jsonEncode(safe);
}
