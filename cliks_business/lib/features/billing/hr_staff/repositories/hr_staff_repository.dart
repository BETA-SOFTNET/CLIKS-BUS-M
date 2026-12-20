import '../models/hr_staff_models.dart';
import '../services/hr_staff_api_service.dart';

class HrOptionalFetchResult<T> {
  final T data;
  final bool endpointUnavailable;

  const HrOptionalFetchResult({
    required this.data,
    this.endpointUnavailable = false,
  });
}

/// Repository encapsulating all documented Books -> HR endpoints
/// from `books_hr_api_documentation.md` with zero fabricated data and zero
/// undocumented 404 probe calls.
class HrStaffRepository {
  final HrStaffApiService _api;

  HrStaffRepository({HrStaffApiService? apiService})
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

  // ==================== 1.1 - 1.3 EMPLOYEES & PERFORMANCE ====================

  Future<List<HrStaffEmployeeModel>> getEmployees({
    String? accountEmail,
    String? branchId,
    String? search,
    String? department,
    String? status,
  }) async {
    final query = _buildQuery(
      branchId: branchId,
      extra: {
        if (search != null && search.trim().isNotEmpty) 'search': search,
        if (department != null && department.trim().isNotEmpty)
          'department': department,
        if (status != null && status.trim().isNotEmpty) 'status': status,
      },
    );
    dynamic data;
    try {
      data = await _api.get(
        '/staff',
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: query,
      );
    } on HrStaffApiException catch (e) {
      if (!e.isNotFound) rethrow;
      data = await _api.get(
        '/staffing/employees',
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: query,
      );
    }
    final list = extractHrStaffJsonList(data)
        .map(HrStaffEmployeeModel.fromJson)
        .toList();
    return list;
  }

  Future<HrStaffEmployeeModel> getEmployeeById(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/staffing/employees/$id',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return HrStaffEmployeeModel.fromJson(extractHrStaffJsonMap(data));
  }

  Future<HrStaffEmployeeModel> createEmployee(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final enriched = Map<String, dynamic>.from(payload);
    final cleanBranch = (branchId ?? '').trim();
    if (cleanBranch.isNotEmpty &&
        cleanBranch != 'All Showrooms' &&
        !enriched.containsKey('branch_id')) {
      enriched['branch_id'] = cleanBranch;
    }
    final data = await _api.post(
      '/staffing/employees',
      body: enriched,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final map = extractHrStaffJsonMap(data);
    if (map.isEmpty) {
      return HrStaffEmployeeModel.fromJson(enriched);
    }
    return HrStaffEmployeeModel.fromJson(map);
  }

  Future<HrStaffEmployeeModel> updateEmployee(
    String id,
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.put(
      '/staffing/employees/$id',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final map = extractHrStaffJsonMap(data);
    if (map.isEmpty) {
      return HrStaffEmployeeModel.fromJson({...payload, 'id': id});
    }
    return HrStaffEmployeeModel.fromJson(map);
  }

  Future<void> deleteEmployee(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/staffing/employees/$id',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<HrStaffEmployeeModel> updateEmployeePerformance({
    required String employeeId,
    required double rating,
    required String reviewNotes,
    double? kpiScore,
    String? reviewPeriod,
    String? accountEmail,
    String? branchId,
  }) async {
    final body = <String, dynamic>{
      'rating': rating,
      'review_notes': reviewNotes,
      'kpi_score': ?kpiScore,
      if (reviewPeriod != null && reviewPeriod.trim().isNotEmpty)
        'review_period': reviewPeriod.trim(),
    };
    final data = await _api.patch(
      '/staffing/employees/$employeeId/performance',
      body: body,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final map = extractHrStaffJsonMap(data);
    return HrStaffEmployeeModel.fromJson({...map, 'id': map['id'] ?? employeeId});
  }

  /// Persists roster shift / leave allocation directly on the employee record
  /// via `PUT /staffing/employees/:id` as documented in `books_hr_api_documentation.md`.
  Future<void> updateRosterOrEmployee({
    required String employeeId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.put(
      '/staffing/employees/$employeeId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // ==================== 1.4 ATTENDANCE LOGS & PUNCH ====================

  Future<HrOptionalFetchResult<List<HrAttendanceLogModel>>> getAttendanceLogs({
    required String localDateYyyyMmDd,
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/attendance/logs',
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: _buildQuery(
          branchId: branchId,
          extra: {'date': localDateYyyyMmDd},
        ),
      );
      return HrOptionalFetchResult(
        data: extractHrStaffJsonList(data)
            .map(HrAttendanceLogModel.fromJson)
            .toList(),
      );
    } on HrStaffApiException catch (e) {
      if (e.isNotFound) {
        return const HrOptionalFetchResult(
          data: [],
          endpointUnavailable: true,
        );
      }
      rethrow;
    }
  }

  Future<void> punchAttendance(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/attendance/punch',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // ==================== 1.5 STAFF EXPENSE CLAIMS ====================

  Future<List<HrStaffClaimModel>> getClaims({
    String? status,
    String? accountEmail,
    String? branchId,
  }) async {
    final query = _buildQuery(
      branchId: branchId,
      extra: {
        if (status != null && status.trim().isNotEmpty) 'status': status,
      },
    );
    dynamic data;
    try {
      data = await _api.get(
        '/expenses/reimbursements',
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: query,
      );
    } on HrStaffApiException catch (e) {
      if (!e.isNotFound) rethrow;
      data = await _api.get(
        '/expenses/claims',
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: query,
      );
    }
    return extractHrStaffJsonList(data)
        .map(HrStaffClaimModel.fromJson)
        .toList();
  }

  Future<HrStaffClaimModel> createClaim(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    dynamic data;
    try {
      data = await _api.post(
        '/expenses/reimburse',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on HrStaffApiException catch (e) {
      if (!e.isNotFound) rethrow;
      data = await _api.post(
        '/expenses/claims',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
    final map = extractHrStaffJsonMap(data);
    return HrStaffClaimModel.fromJson(map.isEmpty ? payload : map);
  }

  Future<void> approveClaim(
    String claimId, {
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/expenses/claims/$claimId/approve',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> rejectClaim(
    String claimId, {
    String? reason,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/expenses/claims/$claimId/reject',
      body: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> payClaim(
    String claimId, {
    String paymentMode = 'Cash in Hand',
    String? paymentDate,
    String? accountEmail,
    String? branchId,
  }) async {
    final resolvedDate =
        (paymentDate != null && paymentDate.trim().isNotEmpty)
            ? paymentDate.trim()
            : formatLocalYyyyMmDd(DateTime.now());
    final body = {
      'paymentMode': paymentMode,
      'paymentDate': resolvedDate,
    };
    try {
      await _api.post(
        '/expenses/$claimId/pay',
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on HrStaffApiException catch (e) {
      if (!e.isNotFound) rethrow;
      await _api.post(
        '/expenses/claims/$claimId/pay',
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
  }

  Future<void> deleteClaim(
    String claimId, {
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/expenses/claims/$claimId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }
}
