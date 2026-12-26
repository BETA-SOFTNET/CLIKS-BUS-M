import '../models/ca_models.dart';
import '../services/ca_api_service.dart';

/// Repository mapping all documented Books -> Finance -> Audit Center (/ca/*) endpoints.
class CaRepository {
  final CaApiService _api;

  CaRepository({CaApiService? apiService}) : _api = apiService ?? CaApiService();

  // A. ICAI / FIN-PRO Verification
  Future<CaVerificationModel> getIcaiVerification({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/icai-verification',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaVerificationModel.fromJson(data);
    }
    return const CaVerificationModel();
  }

  Future<CaVerificationModel> submitIcaiVerification({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    // Send both doc-style and backend-style keys for compatibility.
    final body = <String, dynamic>{
      ...payload,
      if (payload['membershipNo'] == null && payload['membership_no'] != null)
        'membershipNo': payload['membership_no'],
      if (payload['fullName'] == null && payload['full_name'] != null)
        'fullName': payload['full_name'],
      if (payload['firmName'] == null && payload['firm_name'] != null)
        'firmName': payload['firm_name'],
      if (payload['copNumber'] == null && payload['cop_number'] != null)
        'copNumber': payload['cop_number'],
      if (payload['copNumber'] == null && payload['cop_status'] != null)
        'copNumber': payload['cop_status'],
    };
    final data = await _api.post(
      '/ca/icai-verification',
      body: body,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaVerificationModel.fromJson(data);
    }
    return CaVerificationModel.fromJson(body);
  }

  // B. FIN-PRO Subscription
  Future<dynamic> activateFinPro({
    required String planName,
    String? accountEmail,
    String? branchId,
  }) async {
    final body = {'plan': planName, 'planName': planName};
    try {
      return await _api.post(
        '/ca/activate-finpro',
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      return _api.post(
        '/ca/finpro/activate',
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
  }

  // C. Team Permissions
  Future<CaTeamPermissionsModel> getTeamPermissionsInfo({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/ca/team/permissions',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      if (data is Map<String, dynamic>) {
        return CaTeamPermissionsModel.fromJson(data);
      }
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    return const CaTeamPermissionsModel();
  }

  Future<List<CaPermissionModel>> getTeamPermissions({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/ca/team/permissions',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(
        data,
        const ['permissions', 'items', 'records', 'rows'],
      ).map(CaPermissionModel.fromJson).toList();
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    return const [];
  }

  // D. Team Members (GET /ca/team-members)
  Future<List<CaTeamMemberModel>> getTeamMembers({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/ca/team-members',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(
        data,
        const ['members', 'items', 'records', 'rows'],
      ).map(CaTeamMemberModel.fromJson).toList();
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    return const [];
  }

  // E. Team Requests (POST /ca/team-requests, GET /ca/team-requests)
  Future<dynamic> addTeamMember({
    required String email,
    required String role,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = {'email': email, 'role': role};
    return _api.post(
      '/ca/team-requests',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<List<CaTeamRequestModel>> getTeamRequests({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/ca/team-requests',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(
        data,
        const ['requests', 'items', 'records', 'rows'],
      ).map(CaTeamRequestModel.fromJson).toList();
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    return const [];
  }

  Future<dynamic> inviteTeamMember({
    required String email,
    required String role,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = {'email': email, 'ca_email': email, 'role': role};
    const endpoints = [
      '/ca/invitations',
      '/ca/invitations/outgoing',
      '/ca/team-requests',
      '/ca/requests',
    ];
    for (var i = 0; i < endpoints.length; i++) {
      try {
        return await _api.post(
          endpoints[i],
          body: payload,
          accountEmail: accountEmail,
          branchId: branchId,
        );
      } on CaApiException catch (e) {
        if ((e.statusCode == 404 || e.statusCode == 405) &&
            i < endpoints.length - 1) {
          continue;
        }
        rethrow;
      }
    }
  }

  Future<void> acceptTeamRequest({
    required String requestId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/ca/team-requests/$requestId/accept',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> rejectTeamRequest({
    required String requestId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/ca/team-requests/$requestId/reject',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> acceptClientRequest({
    required String requestId,
    String? accountEmail,
    String? branchId,
  }) async {
    final endpoints = [
      '/ca/invitations/$requestId/accept',
      '/ca/requests/$requestId/accept',
      '/ca/team/requests/$requestId/accept',
    ];
    for (var i = 0; i < endpoints.length; i++) {
      try {
        await _api.post(
          endpoints[i],
          accountEmail: accountEmail,
          branchId: branchId,
        );
        return;
      } on CaApiException catch (e) {
        if (e.statusCode == 404 && i < endpoints.length - 1) {
          continue;
        }
        rethrow;
      }
    }
  }

  Future<void> rejectClientRequest({
    required String requestId,
    String? accountEmail,
    String? branchId,
  }) async {
    final endpoints = [
      '/ca/invitations/$requestId/reject',
      '/ca/requests/$requestId/reject',
      '/ca/team/requests/$requestId/reject',
    ];
    for (var i = 0; i < endpoints.length; i++) {
      try {
        await _api.post(
          endpoints[i],
          accountEmail: accountEmail,
          branchId: branchId,
        );
        return;
      } on CaApiException catch (e) {
        if (e.statusCode == 404 && i < endpoints.length - 1) {
          continue;
        }
        rethrow;
      }
    }
  }

  Future<void> removeTeamMember({
    required String memberId,
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      await _api.delete(
        '/ca/team-members/$memberId',
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on CaApiException catch (e) {
      if (e.statusCode != 404 && e.statusCode != 405) rethrow;
      await _api.delete(
        '/ca/team/members/$memberId',
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
  }

  // F & G & H. Clients, Requests, Invitations
  Future<List<CaClientModel>> getClients({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/clients',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['clients', 'items', 'records', 'rows'],
    ).map(CaClientModel.fromJson).toList();
  }

  Future<CaClientModel> addClient({
    required String name,
    required String email,
    String gstin = '',
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = {
      'name': name,
      'email': email,
      if (gstin.trim().isNotEmpty) 'gstin': gstin.trim(),
    };
    final data = await _api.post(
      '/ca/clients',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaClientModel.fromJson(data);
    }
    return CaClientModel.fromJson(payload);
  }

  Future<dynamic> createDocumentRequest({
    required dynamic clientId,
    required String documentName,
    required String dueDate,
    String priority = 'medium',
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/ca/requests',
      body: {
        'client_id': clientId,
        'document_name': documentName,
        'due_date': dueDate,
        'priority': priority,
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> revokeInvitation({
    required String invitationId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/ca/invitations/$invitationId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<List<CaTeamRequestModel>> getClientRequests({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/requests',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['requests', 'items', 'records', 'rows'],
    ).map(CaTeamRequestModel.fromJson).toList();
  }

  Future<List<CaTeamRequestModel>> getOutgoingInvitations({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/invitations/outgoing',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['invitations', 'items', 'records', 'rows'],
    ).map(CaTeamRequestModel.fromJson).toList();
  }

  Future<List<CaTeamRequestModel>> getIncomingInvitations({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/invitations/incoming',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['invitations', 'items', 'records', 'rows'],
    ).map(CaTeamRequestModel.fromJson).toList();
  }

  // I. Compliance Tasks
  Future<List<CaTaskModel>> getTasks({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/tasks',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['tasks', 'items', 'records', 'rows'],
    ).map(CaTaskModel.fromJson).toList();
  }

  Future<dynamic> createTask({
    required String title,
    required dynamic clientId,
    required String dueDate,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/ca/tasks',
      body: {
        'title': title,
        'client_id': clientId,
        'due_date': dueDate,
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> updateTask({
    required String taskId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.put(
      '/ca/tasks/$taskId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // J. Audit Sessions
  Future<List<CaAuditSessionModel>> getAuditSessions({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/audit-sessions',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['sessions', 'auditSessions', 'items', 'records', 'rows'],
    ).map(CaAuditSessionModel.fromJson).toList();
  }

  Future<CaAuditSessionModel> createAuditSession({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/ca/audit-sessions',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaAuditSessionModel.fromJson(data);
    }
    return CaAuditSessionModel.fromJson(payload);
  }

  // K. Professional Invoices
  Future<List<CaInvoiceModel>> getInvoices({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/invoices',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['invoices', 'items', 'records', 'rows'],
    ).map(CaInvoiceModel.fromJson).toList();
  }

  Future<CaInvoiceModel> createInvoice({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/ca/invoices',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaInvoiceModel.fromJson(data);
    }
    return CaInvoiceModel.fromJson(payload);
  }

  Future<dynamic> payInvoice({
    required String invoiceId,
    required String paymentMethod,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/ca/invoices/$invoiceId/pay',
      body: {'paymentMethod': paymentMethod},
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // L & M & N. Earnings, Payment History, Timesheets
  Future<CaEarningsModel> getEarnings({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/earnings',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaEarningsModel.fromJson(data);
    }
    return const CaEarningsModel();
  }

  Future<List<CaPaymentHistoryModel>> getPaymentHistory({
    String? accountEmail,
    String? branchId,
  }) async {
    // Backend currently serves /ca/payment-history; doc lists /ca/payments/history.
    try {
      final data = await _api.get(
        '/ca/payment-history',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(
        data,
        const ['payments', 'history', 'items', 'records', 'rows'],
      ).map(CaPaymentHistoryModel.fromJson).toList();
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      final data = await _api.get(
        '/ca/payments/history',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(
        data,
        const ['payments', 'history', 'items', 'records', 'rows'],
      ).map(CaPaymentHistoryModel.fromJson).toList();
    }
  }

  Future<List<Map<String, dynamic>>> getTimesheets({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/timesheets',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['timesheets', 'items', 'records', 'rows'],
    );
  }

  // O. Document Vault
  Future<List<Map<String, dynamic>>> getFolders({
    String? accountEmail,
    String? branchId,
  }) async {
    // Backend currently serves /ca/documents/folders; doc lists /ca/folders.
    try {
      final data = await _api.get(
        '/ca/documents/folders',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(data, const ['folders', 'items', 'records', 'rows']);
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      final data = await _api.get(
        '/ca/folders',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(data, const ['folders', 'items', 'records', 'rows']);
    }
  }

  Future<List<Map<String, dynamic>>> getFiles({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/files',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(data, const ['files', 'items', 'records']);
  }

  Future<String> getClientGstStatus({
    required String clientId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/clients/$clientId/gst-status',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      final status =
          data['gstShareStatus'] ?? data['gst_share_status'] ?? data['status'];
      if (status != null && status.toString().trim().isNotEmpty) {
        return status.toString().trim();
      }
    }
    return 'Not Shared';
  }

  Future<List<Map<String, dynamic>>> getClientDocuments({
    required String clientId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/clients/$clientId/documents',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(data, const ['documents', 'files', 'items']);
  }

  // P. TDS History (`/ca/tds` with `/ca/tds-history` fallback)
  Future<List<Map<String, dynamic>>> getTdsHistory({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/ca/tds',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(data, const ['history', 'records', 'items']);
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      final data = await _api.get(
        '/ca/tds-history',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractCaJsonList(data, const ['history', 'records', 'items']);
    }
  }

  Future<dynamic> createTdsRecord({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      return await _api.post(
        '/ca/tds',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      return _api.post(
        '/ca/tds-history',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
  }

  Future<dynamic> updateTdsRecord({
    required String id,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      return await _api.put(
        '/ca/tds/$id',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      return _api.put(
        '/ca/tds-history/$id',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
  }

  Future<void> deleteTdsRecord({
    required String id,
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      await _api.delete(
        '/ca/tds/$id',
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on CaApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      await _api.delete(
        '/ca/tds-history/$id',
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
  }

  // Q. Compliance Scan (Smart Vouching)
  Future<CaComplianceScanModel> runComplianceScan({
    int materiality = 5000,
    dynamic clientId,
    String? accountEmail,
    String? branchId,
  }) async {
    final body = <String, dynamic>{'materiality': materiality};
    if (clientId != null && clientId.toString().trim().isNotEmpty) {
      body['client_id'] = clientId;
    }
    final data = await _api.post(
      '/ca/compliance-scan',
      body: body,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaComplianceScanModel.fromJson(data);
    }
    return const CaComplianceScanModel();
  }

  // R. Chat
  Future<int> getUnreadChatCount({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/ca/chat/unread-count',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      if (data is num) return data.toInt();
      if (data is Map<String, dynamic>) {
        final raw = data['count'] ?? data['unread'] ?? data['unreadCount'] ?? data['unread_count'];
        if (raw is num) return raw.toInt();
        if (raw is String) return int.tryParse(raw.trim()) ?? 0;
      }
      return 0;
    } on CaApiException catch (e) {
      if (e.statusCode == 404) return 0;
      rethrow;
    }
  }

  // S. Owner Portal Credentials
  Future<CaOwnerCredentialsModel> getOwnerGstCredentials({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/owner/gst-credentials',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaOwnerCredentialsModel.fromJson(data);
    }
    if (data is Map) {
      return CaOwnerCredentialsModel.fromJson(Map<String, dynamic>.from(data));
    }
    return const CaOwnerCredentialsModel();
  }

  Future<CaOwnerCredentialsModel> saveOwnerGstCredentials({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    dynamic data;
    try {
      data = await _api.post(
        '/ca/owner/gst-credentials',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on CaApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405) {
        data = await _api.put(
          '/ca/owner/gst-credentials',
          body: payload,
          accountEmail: accountEmail,
          branchId: branchId,
        );
      } else {
        rethrow;
      }
    }
    if (data is Map<String, dynamic>) {
      return CaOwnerCredentialsModel.fromJson(data);
    }
    if (data is Map) {
      return CaOwnerCredentialsModel.fromJson(Map<String, dynamic>.from(data));
    }
    return const CaOwnerCredentialsModel();
  }

  Future<List<CaChatMessageModel>> getChatMessages({
    required String partnerId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/ca/chat/$partnerId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractCaJsonList(
      data,
      const ['messages', 'items', 'records', 'rows'],
    ).map(CaChatMessageModel.fromJson).toList();
  }

  Future<CaChatMessageModel> sendChatMessage({
    required dynamic receiverId,
    required String message,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/ca/chat',
      body: {'receiverId': receiverId, 'message': message},
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return CaChatMessageModel.fromJson(data);
    }
    return CaChatMessageModel(
      id: '',
      senderId: '',
      receiverId: receiverId.toString(),
      message: message,
      createdAt: DateTime.now().toIso8601String(),
    );
  }
}
