import '../../hr_staff/models/hr_staff_models.dart';
import '../../hr_staff/services/hr_staff_api_service.dart';
import '../models/hr_payroll_models.dart';

class HrPayrollOptionalResult<T> {
  final T data;
  final bool endpointUnavailable;

  const HrPayrollOptionalResult({
    required this.data,
    this.endpointUnavailable = false,
  });
}

/// Repository encapsulating all documented Books -> HR -> Payroll endpoints
/// from `books_hr_api_documentation.md`, reusing `HrStaffApiService` for
/// JWT, SSO single-flight gating, 401 refresh, and `x-branch-id` isolation.
class HrPayrollRepository {
  final HrStaffApiService _api;

  HrPayrollRepository({HrStaffApiService? apiService})
      : _api = apiService ?? HrStaffApiService();

  Map<String, String>? _buildQuery({
    String? branchId,
    Map<String, String>? extra,
  }) {
    final q = <String, String>{};
    final cleanBranch = (branchId ?? '').trim();
    if (cleanBranch.isNotEmpty && cleanBranch != 'All Showrooms') {
      q['branch_id'] = cleanBranch;
    }
    if (extra != null) {
      extra.forEach((k, v) {
        if (v.trim().isNotEmpty) q[k] = v.trim();
      });
    }
    return q.isEmpty ? null : q;
  }

  /// Parses employee_id to int when numeric so backend integer FK validation passes,
  /// otherwise keeps string ID.
  dynamic _normalizeEmployeeId(dynamic id) {
    if (id is int) return id;
    final s = id.toString().trim();
    return int.tryParse(s) ?? s;
  }

  // ==================== 2.1 LIST PAYROLL RECORDS ====================

  Future<List<HrPayrollRecord>> getPayroll({
    String? month,
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/payroll',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: _buildQuery(
        branchId: branchId,
        extra: {
          if (month != null && month.trim().isNotEmpty) 'month': month.trim(),
        },
      ),
    );
    return extractHrStaffJsonList(data).map(HrPayrollRecord.fromJson).toList();
  }

  // ==================== 2.2 PROCESS PAYROLL ====================

  Future<HrPayrollProcessResult> processPayroll({
    required String month,
    required List<dynamic> employeeIds,
    bool includeAttendance = true,
    String? branchId,
    String? accountEmail,
  }) async {
    final payload = <String, dynamic>{
      'month': month.trim(),
      'employee_ids': employeeIds.map(_normalizeEmployeeId).toList(),
      'include_attendance': includeAttendance,
    };

    final data = await _api.post(
      '/payroll/process',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    final records = extractHrStaffJsonList(data)
        .map(HrPayrollRecord.fromJson)
        .toList();

    int processedCount = records.length;
    if (data is Map<String, dynamic> && data['processed_count'] != null) {
      final raw = data['processed_count'];
      processedCount = raw is num
          ? raw.toInt()
          : (int.tryParse(raw.toString()) ?? records.length);
    }

    return HrPayrollProcessResult(
      processedCount: processedCount,
      records: records,
    );
  }

  // ==================== 2.3 RELEASE SALARY ====================

  Future<HrPayrollRecord> releaseSalary({
    required String payrollId,
    required String paymentMode,
    required String paymentDate,
    required String referenceNo,
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.post(
      '/payroll/$payrollId/release',
      body: {
        'payment_mode': paymentMode.trim(),
        'payment_date': paymentDate.trim(),
        'reference_no': referenceNo.trim(),
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return HrPayrollRecord.fromJson(extractHrStaffJsonMap(data));
  }

  // ==================== 2.4 LOANS & ADVANCES ====================

  Future<HrPayrollLoan> createLoan({
    required dynamic employeeId,
    required String employeeName,
    required double amount,
    required int emiMonths,
    double interestRate = 0,
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.post(
      '/payroll/loans',
      body: {
        'employee_id': _normalizeEmployeeId(employeeId),
        'amount': amount,
        'emi_months': emiMonths,
        'interest_rate': interestRate,
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return HrPayrollLoan.fromJson(
      extractHrStaffJsonMap(data),
      fallbackEmployeeName: employeeName,
      fallbackEmployeeId: employeeId.toString(),
      fallbackMonths: emiMonths,
      fallbackInterestRate: interestRate,
    );
  }

  Future<HrPayrollAdvance> createAdvance({
    required dynamic employeeId,
    required String employeeName,
    required double amount,
    required String reason,
    String? recoveryMonth,
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.post(
      '/payroll/advances',
      body: {
        'employee_id': _normalizeEmployeeId(employeeId),
        'amount': amount,
        'reason': reason.trim(),
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return HrPayrollAdvance.fromJson(
      extractHrStaffJsonMap(data),
      fallbackEmployeeName: employeeName,
      fallbackEmployeeId: employeeId.toString(),
      fallbackReason: reason.trim(),
      fallbackRecoveryMonth: recoveryMonth ?? '',
    );
  }

  Future<HrPayrollOptionalResult<List<HrPayrollLoan>>> getLoans({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/payroll/loans',
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: _buildQuery(branchId: branchId),
      );
      return HrPayrollOptionalResult(
        data: extractHrStaffJsonList(data)
            .map((j) => HrPayrollLoan.fromJson(j))
            .toList(),
      );
    } on HrStaffApiException catch (e) {
      if (e.isNotFound) {
        return const HrPayrollOptionalResult(data: [], endpointUnavailable: true);
      }
      rethrow;
    }
  }

  Future<HrPayrollOptionalResult<List<HrPayrollAdvance>>> getAdvances({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/payroll/advances',
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: _buildQuery(branchId: branchId),
      );
      return HrPayrollOptionalResult(
        data: extractHrStaffJsonList(data)
            .map((j) => HrPayrollAdvance.fromJson(j))
            .toList(),
      );
    } on HrStaffApiException catch (e) {
      if (e.isNotFound) {
        return const HrPayrollOptionalResult(data: [], endpointUnavailable: true);
      }
      rethrow;
    }
  }

  Future<bool> deleteLoan({
    required String loanId,
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      await _api.delete(
        '/payroll/loans/$loanId',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return true;
    } on HrStaffApiException catch (e) {
      if (e.isNotFound) return false;
      rethrow;
    }
  }

  Future<bool> deleteAdvance({
    required String advanceId,
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      await _api.delete(
        '/payroll/advances/$advanceId',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return true;
    } on HrStaffApiException catch (e) {
      if (e.isNotFound) return false;
      rethrow;
    }
  }

  // ==================== 2.5 UPDATE / DELETE PAYROLL ====================

  Future<HrPayrollRecord> updatePayroll({
    required String payrollId,
    double? bonus,
    double? deductions,
    String? branchId,
    String? accountEmail,
  }) async {
    final body = <String, dynamic>{};
    if (bonus != null) body['bonus'] = bonus;
    if (deductions != null) body['deductions'] = deductions;

    final data = await _api.put(
      '/payroll/$payrollId',
      body: body,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return HrPayrollRecord.fromJson(extractHrStaffJsonMap(data));
  }

  Future<void> deletePayroll({
    required String payrollId,
    String? branchId,
    String? accountEmail,
  }) async {
    await _api.delete(
      '/payroll/$payrollId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }
}
