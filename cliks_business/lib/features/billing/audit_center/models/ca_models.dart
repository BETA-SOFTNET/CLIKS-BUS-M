// Audit Center (CA / FIN-PRO) models mapped strictly from backend API contracts.
// No hardcoded or dummy compliance tasks, emails, invoices, or payments are generated.

double _caToDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }
  return 0.0;
}

int _caToInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

String _caToStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

bool _caToBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    return lower == 'true' ||
        lower == '1' ||
        lower == 'yes' ||
        lower == 'granted' ||
        lower == 'enabled' ||
        lower == 'active';
  }
  return false;
}

List<Map<String, dynamic>> extractCaJsonList(
  dynamic data, [
  List<String> keys = const ['items', 'records', 'rows', 'list', 'data'],
]) {
  if (data is List) {
    return data.whereType<Map<String, dynamic>>().toList();
  }
  if (data is Map<String, dynamic>) {
    for (final key in keys) {
      final v = data[key];
      if (v is List) {
        return v.whereType<Map<String, dynamic>>().toList();
      }
    }
  }
  return const [];
}

class CaTaskModel {
  final String id;
  final String title;
  final String description;
  final String dueDate;
  final String priority;
  final String status;
  final String assignedTo;
  final String clientName;
  final String uploadStatus;
  final int documentCount;

  const CaTaskModel({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.priority,
    required this.status,
    this.assignedTo = '',
    this.clientName = '',
    this.uploadStatus = '',
    this.documentCount = 0,
  });

  factory CaTaskModel.fromJson(Map<String, dynamic> json) {
    final docs = json['documents'] ?? json['attachments'];
    final docCount = docs is List ? docs.length : _caToInt(json['document_count']);
    final uploadedFlag = _caToBool(json['uploaded'] ?? json['is_uploaded']);
    final rawUploadStatus = _caToStr(json['upload_status'] ?? json['uploadStatus']);

    return CaTaskModel(
      id: _caToStr(json['id'] ?? json['_id']),
      title: _caToStr(json['title'] ?? json['task'] ?? json['name'], 'Untitled Task'),
      description: _caToStr(json['description'] ?? json['notes']),
      dueDate: _caToStr(json['due_date'] ?? json['dueDate']),
      priority: _caToStr(json['priority'], 'Medium'),
      status: _caToStr(json['status'] ?? json['filing_status'], 'Pending'),
      assignedTo: _caToStr(json['assigned_to'] ?? json['ca_email'] ?? json['ca_name']),
      clientName: _caToStr(json['client_name'] ?? json['client']),
      uploadStatus: rawUploadStatus.isNotEmpty
          ? rawUploadStatus
          : (uploadedFlag ? 'Uploaded' : (docCount > 0 ? '$docCount file(s)' : 'None')),
      documentCount: docCount,
    );
  }
}

class CaClientModel {
  final String id;
  final String name;
  final String email;
  final String status;
  final String connectedAt;
  final String role;
  final String regime;
  final double income;
  final int pendingFilings;

  const CaClientModel({
    required this.id,
    required this.name,
    required this.email,
    required this.status,
    this.connectedAt = '',
    this.role = '',
    this.regime = '',
    this.income = 0.0,
    this.pendingFilings = 0,
  });

  factory CaClientModel.fromJson(Map<String, dynamic> json) {
    return CaClientModel(
      id: _caToStr(json['id'] ?? json['client_id'] ?? json['_id']),
      name: _caToStr(
        json['name'] ?? json['client_name'] ?? json['ca_name'] ?? json['partner_name'],
      ),
      email: _caToStr(
        json['email'] ?? json['ca_email'] ?? json['partner_email'] ?? json['client_email'],
      ),
      status: _caToStr(json['status'], 'CONNECTED').toUpperCase(),
      connectedAt: _caToStr(
        json['connected_at'] ?? json['connectedAt'] ?? json['created_at'],
      ),
      role: _caToStr(json['role'], 'FIN-PRO Partner'),
      regime: _caToStr(json['regime']),
      income: _caToDouble(
        json['income'] ?? json['est_income'] ?? json['estIncome'],
      ),
      pendingFilings: _caToInt(
        json['pendingFilings'] ?? json['pending_filings'],
        0,
      ),
    );
  }
}

class CaComplianceScanModel {
  final int compliance;
  final int issues;
  final String status;
  final int itemsChecked;
  final List<Map<String, dynamic>> flaggedExpenses;

  const CaComplianceScanModel({
    this.compliance = 100,
    this.issues = 0,
    this.status = 'Compliant',
    this.itemsChecked = 0,
    this.flaggedExpenses = const [],
  });

  factory CaComplianceScanModel.fromJson(Map<String, dynamic> json) {
    final rawFlagged = json['flaggedExpenses'] ?? json['flagged_expenses'];
    final flaggedList = rawFlagged is List
        ? rawFlagged.whereType<Map<String, dynamic>>().toList()
        : const <Map<String, dynamic>>[];
    final rawIssues = json['issues'];
    final issueCount = rawIssues is List
        ? rawIssues.length
        : _caToInt(rawIssues ?? json['issue_count'], 0);
    return CaComplianceScanModel(
      compliance: _caToInt(json['compliance'] ?? json['score'], 100),
      issues: issueCount,
      status: _caToStr(
        json['status'] ?? (issueCount == 0 ? 'Compliant' : 'Needs Review'),
        'Compliant',
      ),
      itemsChecked: _caToInt(json['itemsChecked'] ?? json['items_checked'], 0),
      flaggedExpenses: flaggedList,
    );
  }
}

class CaTeamPermissionsModel {
  final bool canManageTeam;
  final String role;
  final bool isMainAuditor;
  final String mainAuditorEmail;

  const CaTeamPermissionsModel({
    this.canManageTeam = false,
    this.role = '',
    this.isMainAuditor = false,
    this.mainAuditorEmail = '',
  });

  factory CaTeamPermissionsModel.fromJson(Map<String, dynamic> json) {
    return CaTeamPermissionsModel(
      canManageTeam: _caToBool(json['canManageTeam'] ?? json['can_manage_team']),
      role: _caToStr(json['role']),
      isMainAuditor: _caToBool(json['isMainAuditor'] ?? json['is_main_auditor']),
      mainAuditorEmail: _caToStr(
        json['mainAuditorEmail'] ?? json['main_auditor_email'],
      ),
    );
  }
}

class CaTeamMemberModel {
  final String id;
  final String caUserId;
  final String userId;
  final String name;
  final String email;
  final String role;
  final String status;
  final String joinedAt;

  const CaTeamMemberModel({
    required this.id,
    this.caUserId = '',
    this.userId = '',
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.joinedAt = '',
  });

  factory CaTeamMemberModel.fromJson(Map<String, dynamic> json) {
    return CaTeamMemberModel(
      id: _caToStr(json['id'] ?? json['member_id'] ?? json['_id']),
      caUserId: _caToStr(json['ca_user_id'] ?? json['caUserId']),
      userId: _caToStr(json['user_id'] ?? json['userId']),
      name: _caToStr(json['name'] ?? json['member_name']),
      email: _caToStr(json['email'] ?? json['member_email']),
      role: _caToStr(json['role'], 'Team Member'),
      status: _caToStr(json['status'], 'Active'),
      joinedAt: _caToStr(json['joined_at'] ?? json['created_at']),
    );
  }
}

class CaTeamRequestModel {
  final String id;
  final String email;
  final String name;
  final String role;
  final String type;
  final String status;
  final String createdAt;
  final String title;
  final String description;
  final String dueDate;
  final String priority;
  final String docType;
  final String attachedFile;
  final String advisorEmail;
  final String clientName;
  final String clientEmail;
  final String caUserId;

  const CaTeamRequestModel({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.type = '',
    required this.status,
    this.createdAt = '',
    this.title = '',
    this.description = '',
    this.dueDate = '',
    this.priority = '',
    this.docType = '',
    this.attachedFile = '',
    this.advisorEmail = '',
    this.clientName = '',
    this.clientEmail = '',
    this.caUserId = '',
  });

  factory CaTeamRequestModel.fromJson(Map<String, dynamic> json) {
    final cName = _caToStr(json['clientName'] ?? json['client_name']);
    final cEmail = _caToStr(json['clientEmail'] ?? json['client_email']);
    final aEmail = _caToStr(json['advisorEmail'] ?? json['advisor_email']);
    return CaTeamRequestModel(
      id: _caToStr(json['id'] ?? json['_id']),
      email: _caToStr(
        json['email'] ??
            json['recipient_email'] ??
            json['sender_email'] ??
            (cEmail.isNotEmpty ? cEmail : aEmail),
      ),
      name: _caToStr(
        json['name'] ??
            json['sender_name'] ??
            json['recipient_name'] ??
            cName,
      ),
      role: _caToStr(json['role'], 'Accountant'),
      type: _caToStr(json['type'] ?? json['direction']),
      status: _caToStr(json['status'], 'Pending'),
      createdAt: _caToStr(
        json['createdAt'] ?? json['created_at'] ?? json['sent_at'],
      ),
      title: _caToStr(json['title']),
      description: _caToStr(json['description']),
      dueDate: _caToStr(json['dueDate'] ?? json['due_date']),
      priority: _caToStr(json['priority']),
      docType: _caToStr(json['docType'] ?? json['doc_type']),
      attachedFile: _caToStr(json['attachedFile'] ?? json['attached_file']),
      advisorEmail: aEmail,
      clientName: cName,
      clientEmail: cEmail,
      caUserId: _caToStr(json['caUserId'] ?? json['ca_user_id']),
    );
  }
}

class CaPortalCredentialModel {
  final String username;
  final String password;
  final String sharedStatus;
  final bool isShared;

  const CaPortalCredentialModel({
    this.username = '',
    this.password = '',
    this.sharedStatus = 'Not Shared',
    this.isShared = false,
  });

  factory CaPortalCredentialModel.fromJson(Map<String, dynamic> json) {
    final status = _caToStr(
      json['sharedStatus'] ?? json['shared_status'],
      'Not Shared',
    );
    final sharedFlag = json['isShared'] == true ||
        json['is_shared'] == true ||
        status.toLowerCase() == 'shared';
    return CaPortalCredentialModel(
      username: _caToStr(json['username']),
      password: _caToStr(json['password']),
      sharedStatus: status,
      isShared: sharedFlag,
    );
  }
}

class CaOwnerCredentialsModel {
  final String gstUsername;
  final String gstPassword;
  final String gstShareStatus;
  final Map<String, CaPortalCredentialModel> portals;

  const CaOwnerCredentialsModel({
    this.gstUsername = '',
    this.gstPassword = '',
    this.gstShareStatus = 'Not Shared',
    this.portals = const {},
  });

  CaPortalCredentialModel forPortalKey(String key) {
    final match = portals[key.toLowerCase()];
    if (match != null) return match;
    if (key.toLowerCase() == 'gst') {
      return CaPortalCredentialModel(
        username: gstUsername,
        password: gstPassword,
        sharedStatus: gstShareStatus,
        isShared: gstShareStatus.toLowerCase() == 'shared',
      );
    }
    return const CaPortalCredentialModel();
  }

  factory CaOwnerCredentialsModel.fromJson(Map<String, dynamic> json) {
    final parsedPortals = <String, CaPortalCredentialModel>{};
    final rawPortals = json['portals'];
    if (rawPortals is Map) {
      rawPortals.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          parsedPortals[k.toString().toLowerCase()] =
              CaPortalCredentialModel.fromJson(v);
        } else if (v is Map) {
          parsedPortals[k.toString().toLowerCase()] =
              CaPortalCredentialModel.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }
    return CaOwnerCredentialsModel(
      gstUsername: _caToStr(json['gstUsername'] ?? json['gst_username']),
      gstPassword: _caToStr(json['gstPassword'] ?? json['gst_password']),
      gstShareStatus: _caToStr(
        json['gstShareStatus'] ?? json['gst_share_status'],
        'Not Shared',
      ),
      portals: parsedPortals,
    );
  }
}

class CaPermissionModel {
  final String key;
  final String title;
  final String description;
  final bool granted;
  final String role;

  const CaPermissionModel({
    required this.key,
    required this.title,
    required this.description,
    required this.granted,
    this.role = '',
  });

  factory CaPermissionModel.fromJson(Map<String, dynamic> json) {
    return CaPermissionModel(
      key: _caToStr(json['key'] ?? json['code'] ?? json['id']),
      title: _caToStr(json['title'] ?? json['name'] ?? json['permission']),
      description: _caToStr(json['description'] ?? json['subtitle']),
      granted: _caToBool(json['granted'] ?? json['enabled'] ?? json['allowed'] ?? json['status']),
      role: _caToStr(json['role']),
    );
  }
}

class CaInvoiceModel {
  final String id;
  final String invoiceNumber;
  final String caName;
  final String caEmail;
  final String title;
  final String invoiceDate;
  final String dueDate;
  final String duration;
  final double professionalFee;
  final double gstAmount;
  final double grandTotal;
  final String status;
  final String paymentMethod;
  final String? pdfUrl;

  const CaInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.caName,
    required this.caEmail,
    required this.title,
    required this.invoiceDate,
    required this.dueDate,
    this.duration = '',
    required this.professionalFee,
    required this.gstAmount,
    required this.grandTotal,
    required this.status,
    this.paymentMethod = '',
    this.pdfUrl,
  });

  factory CaInvoiceModel.fromJson(Map<String, dynamic> json) {
    final idStr = _caToStr(json['id'] ?? json['_id']);
    final fee = _caToDouble(json['professional_fee'] ?? json['fee'] ?? json['amount']);
    final gst = _caToDouble(json['gst_amount'] ?? json['gst']);
    final total = _caToDouble(
      json['grand_total'] ?? json['total_amount'] ?? json['amount'],
    );
    return CaInvoiceModel(
      id: idStr,
      invoiceNumber: _caToStr(
        json['invoice_number'] ?? json['invoiceNumber'],
        idStr.isNotEmpty ? 'INV-$idStr' : '',
      ),
      caName: _caToStr(json['ca_name'] ?? json['accountant_name']),
      caEmail: _caToStr(json['ca_email'] ?? json['accountant_email']),
      title: _caToStr(json['title'], 'Professional Audit Fee'),
      invoiceDate: _caToStr(json['audit_date'] ?? json['invoice_date'] ?? json['created_at']),
      dueDate: _caToStr(json['due_date'] ?? json['dueDate']),
      duration: _caToStr(json['duration'] ?? json['total_duration']),
      professionalFee: fee,
      gstAmount: gst,
      grandTotal: total > 0 ? total : (fee + gst),
      status: _caToStr(json['status'] ?? json['payment_status'], 'PENDING').toUpperCase(),
      paymentMethod: _caToStr(json['payment_method'] ?? json['paymentMethod']),
      pdfUrl: json['pdf_url']?.toString() ?? json['pdfUrl']?.toString(),
    );
  }
}

class CaPaymentHistoryModel {
  final String id;
  final String invoiceNumber;
  final String accountant;
  final double amount;
  final double gst;
  final double totalAmount;
  final String paymentDate;
  final String paymentMethod;
  final String transactionRef;
  final String status;

  const CaPaymentHistoryModel({
    required this.id,
    required this.invoiceNumber,
    required this.accountant,
    required this.amount,
    required this.gst,
    required this.totalAmount,
    required this.paymentDate,
    required this.paymentMethod,
    required this.transactionRef,
    required this.status,
  });

  factory CaPaymentHistoryModel.fromJson(Map<String, dynamic> json) {
    final idStr = _caToStr(json['id'] ?? json['payment_id'] ?? json['_id']);
    final amt = _caToDouble(json['amount'] ?? json['amount_paid']);
    final gstVal = _caToDouble(json['gst'] ?? json['gst_amount']);
    final total = _caToDouble(json['total_amount'] ?? json['grand_total']);
    return CaPaymentHistoryModel(
      id: idStr,
      invoiceNumber: _caToStr(json['invoice_number'] ?? json['invoiceNumber'], '—'),
      accountant: _caToStr(json['accountant'] ?? json['ca_email'] ?? json['ca_name'], '—'),
      amount: amt,
      gst: gstVal,
      totalAmount: total > 0 ? total : amt + gstVal,
      paymentDate: _caToStr(json['payment_date'] ?? json['paid_at'] ?? json['created_at']),
      paymentMethod: _caToStr(json['payment_method'] ?? json['paymentMethod'], '—'),
      transactionRef: _caToStr(json['transaction_ref'] ?? json['reference'] ?? json['txn_id'], '—'),
      status: _caToStr(json['status'], 'PAID').toUpperCase(),
    );
  }
}

class CaEarningsModel {
  final double totalEarnings;
  final double pendingInvoices;
  final int completedAudits;

  const CaEarningsModel({
    this.totalEarnings = 0.0,
    this.pendingInvoices = 0.0,
    this.completedAudits = 0,
  });

  factory CaEarningsModel.fromJson(Map<String, dynamic> json) {
    return CaEarningsModel(
      totalEarnings: _caToDouble(json['totalEarnings'] ?? json['total_earnings']),
      pendingInvoices: _caToDouble(json['pendingInvoices'] ?? json['pending_invoices']),
      completedAudits: _caToInt(json['completedAudits'] ?? json['completed_audits']),
    );
  }
}

class CaVerificationModel {
  final String id;
  final String userId;
  final String fullName;
  final String firmName;
  final String membershipNumber;
  final String email;
  final String copStatus;
  final String associateFellow;
  final String region;
  final String address;
  final String status;
  final String rejectionReason;
  final String verifiedAt;
  final String createdAt;
  final String updatedAt;
  final bool isVerified;
  final bool isSubscribed;
  final Map<String, dynamic>? subscription;

  const CaVerificationModel({
    this.id = '',
    this.userId = '',
    this.fullName = '',
    this.firmName = '',
    this.membershipNumber = '',
    this.email = '',
    this.copStatus = '',
    this.associateFellow = '',
    this.region = '',
    this.address = '',
    this.status = 'UNVERIFIED',
    this.rejectionReason = '',
    this.verifiedAt = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.isVerified = false,
    this.isSubscribed = false,
    this.subscription,
  });

  bool get isPending => status == 'PENDING' || status == 'SUBMITTED';
  bool get isRejected => status == 'REJECTED';

  factory CaVerificationModel.fromJson(Map<String, dynamic> json) {
    final statusStr = _caToStr(
      json['status'] ?? json['verification_status'],
      'UNVERIFIED',
    ).toUpperCase();
    final rawSub = json['subscription'];
    final rawPlan = json['plan'] ?? json['planName'] ?? json['plan_name'];
    final subscriptionMap = rawSub is Map<String, dynamic>
        ? rawSub
        : (rawPlan != null && rawPlan.toString().trim().isNotEmpty
            ? <String, dynamic>{'plan_name': rawPlan.toString().trim()}
            : null);
    final subscribedFlag = _caToBool(
      json['isSubscribed'] ??
          json['is_subscribed'] ??
          json['finpro_active'] ??
          json['finProActive'],
    );
    return CaVerificationModel(
      id: _caToStr(json['id'] ?? json['_id']),
      userId: _caToStr(json['user_id'] ?? json['userId']),
      fullName: _caToStr(json['full_name'] ?? json['fullName']),
      firmName: _caToStr(json['firm_name'] ?? json['firmName']),
      membershipNumber: _caToStr(
        json['membership_no'] ??
            json['membershipNo'] ??
            json['membership_number'] ??
            json['icai_number'],
      ),
      email: _caToStr(json['email']),
      copStatus: _caToStr(
        json['cop_status'] ?? json['copStatus'] ?? json['copNumber'],
      ),
      associateFellow: _caToStr(
        json['associate_fellow'] ?? json['associateFellow'],
      ),
      region: _caToStr(json['region']),
      address: _caToStr(json['address']),
      status: statusStr,
      rejectionReason: _caToStr(
        json['rejection_reason'] ?? json['rejectionReason'],
      ),
      verifiedAt: _caToStr(json['verified_at'] ?? json['verifiedAt']),
      createdAt: _caToStr(json['created_at'] ?? json['createdAt']),
      updatedAt: _caToStr(json['updated_at'] ?? json['updatedAt']),
      isVerified:
          _caToBool(json['isVerified'] ?? json['is_verified']) ||
          statusStr == 'VERIFIED',
      isSubscribed: subscribedFlag || subscriptionMap != null || _caToBool(json['active']),
      subscription: subscriptionMap,
    );
  }
}

class CaAuditSessionModel {
  final String id;
  final String clientName;
  final String status;
  final String sessionDate;
  final String professional;

  const CaAuditSessionModel({
    required this.id,
    required this.clientName,
    required this.status,
    required this.sessionDate,
    required this.professional,
  });

  factory CaAuditSessionModel.fromJson(Map<String, dynamic> json) {
    return CaAuditSessionModel(
      id: _caToStr(json['id'] ?? json['_id']),
      clientName: _caToStr(json['client_name'] ?? json['client'], '—'),
      status: _caToStr(json['status'], 'ACTIVE').toUpperCase(),
      sessionDate: _caToStr(json['session_date'] ?? json['created_at']),
      professional: _caToStr(json['ca_name'] ?? json['ca_email'] ?? json['professional'], '—'),
    );
  }
}

class CaChatMessageModel {
  final String id;
  final String senderId;
  final String receiverId;
  final String message;
  final String createdAt;

  const CaChatMessageModel({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.message,
    required this.createdAt,
  });

  factory CaChatMessageModel.fromJson(Map<String, dynamic> json) {
    return CaChatMessageModel(
      id: _caToStr(json['id'] ?? json['_id']),
      senderId: _caToStr(json['sender_id'] ?? json['senderId']),
      receiverId: _caToStr(json['receiver_id'] ?? json['receiverId']),
      message: _caToStr(json['message'] ?? json['text'] ?? json['content']),
      createdAt: _caToStr(json['created_at'] ?? json['createdAt']),
    );
  }
}
