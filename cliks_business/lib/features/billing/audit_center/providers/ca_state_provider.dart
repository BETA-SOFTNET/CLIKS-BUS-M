import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/navigation/navigation_provider.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/ca_models.dart';
import '../repositories/ca_repository.dart';
import '../services/ca_api_service.dart';

enum CaLoadStatus { initial, loading, loaded, error }

class CaResourceState<T> {
  final T data;
  final CaLoadStatus status;
  final String? error;
  final DateTime? lastFetchedAt;

  const CaResourceState({
    required this.data,
    this.status = CaLoadStatus.initial,
    this.error,
    this.lastFetchedAt,
  });

  bool get isLoading => status == CaLoadStatus.loading;
  bool get hasError => status == CaLoadStatus.error;
  bool get isLoaded => status == CaLoadStatus.loaded;

  bool isStale([Duration maxAge = const Duration(minutes: 2)]) {
    if (lastFetchedAt == null) return true;
    return DateTime.now().difference(lastFetchedAt!) > maxAge;
  }

  CaResourceState<T> copyWith({
    T? data,
    CaLoadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? lastFetchedAt,
  }) {
    return CaResourceState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class CaState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final CaResourceState<List<CaTaskModel>> tasks;
  final CaResourceState<List<CaClientModel>> clients;
  final CaResourceState<List<CaTeamMemberModel>> teamMembers;
  final CaResourceState<List<CaTeamRequestModel>> teamRequests;
  final CaResourceState<List<CaTeamRequestModel>> clientRequests;
  final CaResourceState<List<CaTeamRequestModel>> outgoingInvitations;
  final CaResourceState<List<CaTeamRequestModel>> incomingInvitations;
  final CaResourceState<CaOwnerCredentialsModel> ownerCredentials;
  final CaResourceState<List<CaPermissionModel>> permissions;
  final CaResourceState<List<CaInvoiceModel>> invoices;
  final CaResourceState<List<CaPaymentHistoryModel>> payments;
  final CaResourceState<CaEarningsModel> earnings;
  final CaResourceState<List<CaAuditSessionModel>> auditSessions;
  final CaResourceState<List<CaChatMessageModel>> chatMessages;
  final CaResourceState<CaVerificationModel> icaiVerification;
  final CaResourceState<List<Map<String, dynamic>>> folders;
  final CaResourceState<CaTeamPermissionsModel> teamPermissions;
  final CaResourceState<List<Map<String, dynamic>>> timesheets;
  final CaResourceState<List<Map<String, dynamic>>> rule11Logs;
  final CaResourceState<CaComplianceScanModel> complianceScan;
  final Map<String, String> clientGstStatusByClientId;
  final Map<String, List<Map<String, dynamic>>> clientDocumentsByClientId;
  final int unreadChatCount;
  final String selectedClientId;

  const CaState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isSubmitting = false,
    this.tasks = const CaResourceState(data: []),
    this.clients = const CaResourceState(data: []),
    this.teamMembers = const CaResourceState(data: []),
    this.teamRequests = const CaResourceState(data: []),
    this.clientRequests = const CaResourceState(data: []),
    this.outgoingInvitations = const CaResourceState(data: []),
    this.incomingInvitations = const CaResourceState(data: []),
    this.ownerCredentials = const CaResourceState(data: CaOwnerCredentialsModel()),
    this.permissions = const CaResourceState(data: []),
    this.invoices = const CaResourceState(data: []),
    this.payments = const CaResourceState(data: []),
    this.earnings = const CaResourceState(data: CaEarningsModel()),
    this.auditSessions = const CaResourceState(data: []),
    this.chatMessages = const CaResourceState(data: []),
    this.icaiVerification = const CaResourceState(data: CaVerificationModel()),
    this.folders = const CaResourceState(data: []),
    this.teamPermissions = const CaResourceState(data: CaTeamPermissionsModel()),
    this.timesheets = const CaResourceState(data: []),
    this.rule11Logs = const CaResourceState(data: []),
    this.complianceScan = const CaResourceState(data: CaComplianceScanModel()),
    this.clientGstStatusByClientId = const {},
    this.clientDocumentsByClientId = const {},
    this.unreadChatCount = 0,
    this.selectedClientId = '',
  });

  factory CaState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return CaState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  /// All connected @bnxmail.com partners (from /ca/clients and /ca/team/members).
  List<({String id, String email, String name, String connectedAt, String role, bool isTeamMember})>
      get connectedPartners {
    final list = <({String id, String email, String name, String connectedAt, String role, bool isTeamMember})>[];
    final seen = <String>{};
    for (final c in clients.data) {
      final emailLower = c.email.trim().toLowerCase();
      if (!emailLower.endsWith('@bnxmail.com')) continue;
      if (seen.add(emailLower)) {
        list.add((
          id: c.id,
          email: c.email,
          name: c.name,
          connectedAt: c.connectedAt,
          role: c.role,
          isTeamMember: false,
        ));
      }
    }
    for (final m in teamMembers.data) {
      final emailLower = m.email.trim().toLowerCase();
      if (!emailLower.endsWith('@bnxmail.com')) continue;
      if (seen.add(emailLower)) {
        list.add((
          id: m.id,
          email: m.email,
          name: m.name,
          connectedAt: m.joinedAt,
          role: m.role,
          isTeamMember: true,
        ));
      }
    }
    return list;
  }

  /// Primary connected partner (from /ca/clients or active /ca/team/members).
  ({String id, String email, String name, String connectedAt, String role, bool isTeamMember})?
      get primaryPartner {
    final all = connectedPartners;
    return all.isNotEmpty ? all.first : null;
  }

  CaState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    CaResourceState<List<CaTaskModel>>? tasks,
    CaResourceState<List<CaClientModel>>? clients,
    CaResourceState<List<CaTeamMemberModel>>? teamMembers,
    CaResourceState<List<CaTeamRequestModel>>? teamRequests,
    CaResourceState<List<CaTeamRequestModel>>? clientRequests,
    CaResourceState<List<CaTeamRequestModel>>? outgoingInvitations,
    CaResourceState<List<CaTeamRequestModel>>? incomingInvitations,
    CaResourceState<CaOwnerCredentialsModel>? ownerCredentials,
    CaResourceState<List<CaPermissionModel>>? permissions,
    CaResourceState<List<CaInvoiceModel>>? invoices,
    CaResourceState<List<CaPaymentHistoryModel>>? payments,
    CaResourceState<CaEarningsModel>? earnings,
    CaResourceState<List<CaAuditSessionModel>>? auditSessions,
    CaResourceState<List<CaChatMessageModel>>? chatMessages,
    CaResourceState<CaVerificationModel>? icaiVerification,
    CaResourceState<List<Map<String, dynamic>>>? folders,
    CaResourceState<CaTeamPermissionsModel>? teamPermissions,
    CaResourceState<List<Map<String, dynamic>>>? timesheets,
    CaResourceState<List<Map<String, dynamic>>>? rule11Logs,
    CaResourceState<CaComplianceScanModel>? complianceScan,
    Map<String, String>? clientGstStatusByClientId,
    Map<String, List<Map<String, dynamic>>>? clientDocumentsByClientId,
    int? unreadChatCount,
    String? selectedClientId,
  }) {
    return CaState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      tasks: tasks ?? this.tasks,
      clients: clients ?? this.clients,
      teamMembers: teamMembers ?? this.teamMembers,
      teamRequests: teamRequests ?? this.teamRequests,
      clientRequests: clientRequests ?? this.clientRequests,
      outgoingInvitations: outgoingInvitations ?? this.outgoingInvitations,
      incomingInvitations: incomingInvitations ?? this.incomingInvitations,
      ownerCredentials: ownerCredentials ?? this.ownerCredentials,
      permissions: permissions ?? this.permissions,
      invoices: invoices ?? this.invoices,
      payments: payments ?? this.payments,
      earnings: earnings ?? this.earnings,
      auditSessions: auditSessions ?? this.auditSessions,
      chatMessages: chatMessages ?? this.chatMessages,
      icaiVerification: icaiVerification ?? this.icaiVerification,
      folders: folders ?? this.folders,
      teamPermissions: teamPermissions ?? this.teamPermissions,
      timesheets: timesheets ?? this.timesheets,
      rule11Logs: rule11Logs ?? this.rule11Logs,
      complianceScan: complianceScan ?? this.complianceScan,
      clientGstStatusByClientId:
          clientGstStatusByClientId ?? this.clientGstStatusByClientId,
      clientDocumentsByClientId:
          clientDocumentsByClientId ?? this.clientDocumentsByClientId,
      unreadChatCount: unreadChatCount ?? this.unreadChatCount,
      selectedClientId: selectedClientId ?? this.selectedClientId,
    );
  }
}

class CaStateNotifier extends StateNotifier<CaState> {
  final CaRepository _repo;
  final void Function(bool visible)? onFinProAccessChanged;
  bool _initialized = false;

  CaStateNotifier(
    this._repo, {
    String accountKey = '',
    String branchScope = 'All Showrooms',
    this.onFinProAccessChanged,
  }) : super(CaState.fresh(
          accountKey: accountKey,
          branchScope: branchScope,
          generation: 1,
        ));

  void _syncFinProTopButton(CaVerificationModel verification) {
    onFinProAccessChanged?.call(
      verification.isVerified && verification.isSubscribed,
    );
  }

  String? get _effectiveAccountEmail =>
      state.accountKey.trim().isNotEmpty ? state.accountKey.trim() : null;

  String? get _effectiveBranchId {
    final b = state.branchScope.trim();
    if (b.isEmpty || b.toLowerCase().startsWith('all ')) return null;
    return b;
  }

  void syncContext({
    required String accountKey,
    required String branchScope,
  }) {
    final normAcct = accountKey.trim().toLowerCase();
    final normBranch = branchScope.trim();
    if (normAcct == state.accountKey && normBranch == state.branchScope) return;
    state = CaState.fresh(
      accountKey: normAcct,
      branchScope: normBranch,
      generation: state.generation + 1,
    );
    _initialized = false;
    onFinProAccessChanged?.call(false);
    if (normAcct.isNotEmpty) {
      initializeIfNeeded();
    }
  }

  Future<void> initializeIfNeeded() async {
    if (state.accountKey.trim().isEmpty) return;
    if (_initialized) return;
    _initialized = true;
    await refreshAll();
  }

  Future<void> refreshAll() async {
    if (state.accountKey.trim().isEmpty) return;
    await Future.wait([
      fetchTasks(force: true),
      fetchClients(force: true),
      fetchClientRequests(force: true),
      fetchOwnerCredentials(force: true),
      fetchInvitations(force: true),
      fetchInvoices(force: true),
      fetchPayments(force: true),
      fetchAuditSessions(force: true),
      fetchIcaiVerification(force: true),
      fetchFolders(force: true),
      fetchTeamPermissionsInfo(force: true),
      fetchTeamMembers(force: true),
      fetchTeamRequests(force: true),
      fetchTimesheets(force: true),
    ]);
  }

  Future<void> fetchTasks({bool force = false}) async {
    if (state.tasks.isLoading) return;
    if (!force && state.tasks.isLoaded && !state.tasks.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      tasks: state.tasks.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getTasks(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        tasks: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        tasks: state.tasks.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchClients({bool force = false}) async {
    if (state.clients.isLoading) return;
    if (!force && state.clients.isLoaded && !state.clients.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      clients: state.clients.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getClients(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        clients: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        clients: state.clients.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchTeamMembers({bool force = false}) async {
    if (state.teamMembers.isLoading) return;
    if (!force && state.teamMembers.isLoaded && !state.teamMembers.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      teamMembers: state.teamMembers.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getTeamMembers(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        teamMembers: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        teamMembers: state.teamMembers.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchTeamRequests({bool force = false}) async {
    if (state.teamRequests.isLoading) return;
    final gen = state.generation;
    state = state.copyWith(
      teamRequests: state.teamRequests.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getTeamRequests(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        teamRequests: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        teamRequests: state.teamRequests.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchClientRequests({bool force = false}) async {
    if (state.clientRequests.isLoading) return;
    if (!force &&
        state.clientRequests.isLoaded &&
        !state.clientRequests.isStale()) {
      return;
    }
    final gen = state.generation;
    state = state.copyWith(
      clientRequests: state.clientRequests
          .copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getClientRequests(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        clientRequests: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        clientRequests: state.clientRequests
            .copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchOwnerCredentials({bool force = false}) async {
    if (state.ownerCredentials.isLoading) return;
    if (!force &&
        state.ownerCredentials.isLoaded &&
        !state.ownerCredentials.isStale()) {
      return;
    }
    final gen = state.generation;
    state = state.copyWith(
      ownerCredentials: state.ownerCredentials
          .copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getOwnerGstCredentials(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        ownerCredentials: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        ownerCredentials: state.ownerCredentials
            .copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> saveOwnerCredentials(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await _repo.saveOwnerGstCredentials(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        ownerCredentials: CaResourceState(
          data: updated,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> fetchInvitations({bool force = false}) async {
    final gen = state.generation;
    try {
      final results = await Future.wait([
        _repo.getOutgoingInvitations(
          accountEmail: _effectiveAccountEmail,
          branchId: _effectiveBranchId,
        ),
        _repo.getIncomingInvitations(
          accountEmail: _effectiveAccountEmail,
          branchId: _effectiveBranchId,
        ),
      ]);
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        outgoingInvitations: CaResourceState(
          data: results[0],
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
        incomingInvitations: CaResourceState(
          data: results[1],
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  Future<void> fetchPermissions({bool force = false}) async {
    if (state.permissions.isLoading) return;
    if (!force && state.permissions.isLoaded && !state.permissions.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      permissions: state.permissions.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getTeamPermissions(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        permissions: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        permissions: state.permissions.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchInvoices({bool force = false}) async {
    if (state.invoices.isLoading) return;
    if (!force && state.invoices.isLoaded && !state.invoices.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      invoices: state.invoices.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getInvoices(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        invoices: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        invoices: state.invoices.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<List<Map<String, dynamic>>> getTdsHistory() async {
    return _repo.getTdsHistory(
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<void> saveTdsRecord(Map<String, dynamic> payload) async {
    await _repo.createTdsRecord(
      payload: payload,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<void> updateTdsRecord({
    required String id,
    required Map<String, dynamic> payload,
  }) async {
    await _repo.updateTdsRecord(
      id: id,
      payload: payload,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<void> deleteTdsRecord(String id) async {
    await _repo.deleteTdsRecord(
      id: id,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<CaClientModel> addClient({
    required String name,
    required String email,
    String gstin = '',
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await _repo.addClient(
        name: name,
        email: email,
        gstin: gstin,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return created;
      state = state.copyWith(isSubmitting: false);
      await fetchClients(force: true);
      return created;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> createTask({
    required String title,
    required dynamic clientId,
    required String dueDate,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createTask(
        title: title,
        clientId: clientId,
        dueDate: dueDate,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchTasks(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> createDocumentRequest({
    required dynamic clientId,
    required String documentName,
    required String dueDate,
    String priority = 'medium',
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createDocumentRequest(
        clientId: clientId,
        documentName: documentName,
        dueDate: dueDate,
        priority: priority,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchClientRequests(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> revokeInvitation(String invitationId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.revokeInvitation(
        invitationId: invitationId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchInvitations(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<CaAuditSessionModel> createAuditSession(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await _repo.createAuditSession(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return created;
      state = state.copyWith(isSubmitting: false);
      await fetchAuditSessions(force: true);
      return created;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<CaInvoiceModel> createInvoice(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await _repo.createInvoice(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return created;
      state = state.copyWith(isSubmitting: false);
      await fetchInvoices(force: true);
      return created;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> fetchPayments({bool force = false}) async {
    if (state.payments.isLoading) return;
    if (!force && state.payments.isLoaded && !state.payments.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      payments: state.payments.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getPaymentHistory(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        payments: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      if (e is CaApiException && e.statusCode == 404) {
        state = state.copyWith(
          payments: CaResourceState(
            data: const [],
            status: CaLoadStatus.loaded,
            lastFetchedAt: DateTime.now(),
          ),
        );
        return;
      }
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        payments: state.payments.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchEarnings({bool force = false}) async {
    if (state.earnings.isLoading) return;
    if (!force && state.earnings.isLoaded && !state.earnings.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      earnings: state.earnings.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getEarnings(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        earnings: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      if (e is CaApiException && e.statusCode == 404) {
        state = state.copyWith(
          earnings: CaResourceState(
            data: const CaEarningsModel(),
            status: CaLoadStatus.loaded,
            lastFetchedAt: DateTime.now(),
          ),
        );
        return;
      }
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        earnings: state.earnings.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchAuditSessions({bool force = false}) async {
    final gen = state.generation;
    try {
      final result = await _repo.getAuditSessions(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        auditSessions: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  Future<void> fetchTeamPermissionsInfo({bool force = false}) async {
    if (state.teamPermissions.isLoading) return;
    if (!force &&
        state.teamPermissions.isLoaded &&
        !state.teamPermissions.isStale()) {
      return;
    }
    final gen = state.generation;
    state = state.copyWith(
      teamPermissions: state.teamPermissions.copyWith(
        status: CaLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final result = await _repo.getTeamPermissionsInfo(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        teamPermissions: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        teamPermissions: state.teamPermissions.copyWith(
          status: CaLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> fetchTimesheets({bool force = false}) async {
    if (state.timesheets.isLoading) return;
    if (!force && state.timesheets.isLoaded && !state.timesheets.isStale()) {
      return;
    }
    final gen = state.generation;
    state = state.copyWith(
      timesheets: state.timesheets.copyWith(
        status: CaLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final result = await _repo.getTimesheets(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        timesheets: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        timesheets: state.timesheets.copyWith(
          status: CaLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> fetchIcaiVerification({bool force = false}) async {
    if (state.icaiVerification.isLoading) return;
    if (!force &&
        state.icaiVerification.isLoaded &&
        !state.icaiVerification.isStale()) {
      return;
    }
    final gen = state.generation;
    state = state.copyWith(
      icaiVerification: state.icaiVerification.copyWith(
        status: CaLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final result = await _repo.getIcaiVerification(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        icaiVerification: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
      _syncFinProTopButton(result);
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      if (e is CaApiException && e.statusCode == 404) {
        const empty = CaVerificationModel();
        state = state.copyWith(
          icaiVerification: CaResourceState(
            data: empty,
            status: CaLoadStatus.loaded,
            lastFetchedAt: DateTime.now(),
          ),
        );
        _syncFinProTopButton(empty);
        return;
      }
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        icaiVerification: state.icaiVerification.copyWith(
          status: CaLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> fetchFolders({bool force = false}) async {
    if (state.folders.isLoading) return;
    if (!force && state.folders.isLoaded && !state.folders.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      folders: state.folders.copyWith(
        status: CaLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final result = await _repo.getFolders(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        folders: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      if (e is CaApiException && e.statusCode == 404) {
        state = state.copyWith(
          folders: CaResourceState(
            data: const [],
            status: CaLoadStatus.loaded,
            lastFetchedAt: DateTime.now(),
          ),
        );
        return;
      }
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        folders: state.folders.copyWith(
          status: CaLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<CaVerificationModel> submitIcaiVerification(
    Map<String, dynamic> payload,
  ) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final result = await _repo.submitIcaiVerification(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return result;
      state = state.copyWith(
        isSubmitting: false,
        icaiVerification: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
      _syncFinProTopButton(result);
      return result;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> activateFinPro(String planName) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.activateFinPro(
        planName: planName,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchIcaiVerification(force: true);
      if (!mounted) return;
      if (!state.icaiVerification.data.isSubscribed) {
        final current = state.icaiVerification.data;
        final updated = CaVerificationModel(
          id: current.id,
          userId: current.userId,
          fullName: current.fullName,
          firmName: current.firmName,
          membershipNumber: current.membershipNumber,
          email: current.email,
          copStatus: current.copStatus,
          associateFellow: current.associateFellow,
          region: current.region,
          address: current.address,
          status: current.status,
          rejectionReason: current.rejectionReason,
          verifiedAt: current.verifiedAt,
          createdAt: current.createdAt,
          updatedAt: current.updatedAt,
          isVerified: current.isVerified,
          isSubscribed: true,
          subscription: {'plan_name': planName},
        );
        state = state.copyWith(
          icaiVerification: CaResourceState(
            data: updated,
            status: CaLoadStatus.loaded,
            lastFetchedAt: DateTime.now(),
          ),
        );
        _syncFinProTopButton(updated);
      }
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> fetchUnreadChatCount() async {
    try {
      final count = await _repo.getUnreadChatCount(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(unreadChatCount: count);
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(unreadChatCount: 0);
    }
  }

  Future<void> fetchChatMessages(String partnerId) async {
    if (partnerId.trim().isEmpty) return;
    final gen = state.generation;
    state = state.copyWith(
      chatMessages: state.chatMessages.copyWith(status: CaLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getChatMessages(
        partnerId: partnerId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        chatMessages: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is CaApiException ? e.message : e.toString();
      state = state.copyWith(
        chatMessages: state.chatMessages.copyWith(status: CaLoadStatus.error, error: msg),
      );
    }
  }

  // ── Mutations ──

  Future<void> addTeamMember({
    required String email,
    required String role,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.addTeamMember(
        email: email,
        role: role,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        fetchTeamMembers(force: true),
        fetchTeamRequests(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> fetchClientWorkpaperData(
    String clientId, {
    bool force = false,
  }) async {
    if (clientId.trim().isEmpty) return;
    if (!force &&
        state.clientGstStatusByClientId.containsKey(clientId) &&
        state.clientDocumentsByClientId.containsKey(clientId)) {
      return;
    }
    final gen = state.generation;
    try {
      final results = await Future.wait([
        _repo.getClientGstStatus(
          clientId: clientId,
          accountEmail: _effectiveAccountEmail,
          branchId: _effectiveBranchId,
        ),
        _repo.getClientDocuments(
          clientId: clientId,
          accountEmail: _effectiveAccountEmail,
          branchId: _effectiveBranchId,
        ),
      ]);
      if (!mounted || gen != state.generation) return;
      final gstStatus = results[0] as String;
      final docs = results[1] as List<Map<String, dynamic>>;
      state = state.copyWith(
        clientGstStatusByClientId: {
          ...state.clientGstStatusByClientId,
          clientId: gstStatus,
        },
        clientDocumentsByClientId: {
          ...state.clientDocumentsByClientId,
          clientId: docs,
        },
      );
    } catch (_) {}
  }

  void setSelectedClient(String clientId) {
    if (!mounted || state.selectedClientId == clientId) return;
    state = state.copyWith(selectedClientId: clientId);
  }

  Future<CaComplianceScanModel> runComplianceScan({
    int materiality = 5000,
    dynamic clientId,
  }) async {
    state = state.copyWith(
      complianceScan: state.complianceScan.copyWith(
        status: CaLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final effectiveClientId = clientId ??
          (state.selectedClientId.isNotEmpty ? state.selectedClientId : null);
      final result = await _repo.runComplianceScan(
        materiality: materiality,
        clientId: effectiveClientId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return result;
      state = state.copyWith(
        complianceScan: CaResourceState(
          data: result,
          status: CaLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
      return result;
    } catch (e) {
      if (mounted) {
        final msg = e is CaApiException ? e.message : e.toString();
        state = state.copyWith(
          complianceScan: state.complianceScan.copyWith(
            status: CaLoadStatus.error,
            error: msg,
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> inviteTeamMember({
    required String email,
    String role = 'Accountant',
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.inviteTeamMember(
        email: email,
        role: role,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([fetchClients(force: true), fetchInvitations(force: true)]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> acceptClientRequest(String requestId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.acceptClientRequest(
        requestId: requestId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        fetchClients(force: true),
        fetchClientRequests(force: true),
        fetchInvitations(force: true),
        fetchTeamMembers(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> rejectClientRequest(String requestId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.rejectClientRequest(
        requestId: requestId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        fetchClientRequests(force: true),
        fetchInvitations(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> acceptTeamRequest(String requestId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.acceptTeamRequest(
        requestId: requestId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        fetchTeamMembers(force: true),
        fetchTeamRequests(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> rejectTeamRequest(String requestId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.rejectTeamRequest(
        requestId: requestId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchTeamRequests(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> removeTeamMember(String memberId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.removeTeamMember(
        memberId: memberId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        clients: state.clients.copyWith(
          data: state.clients.data.where((c) => c.id != memberId).toList(),
        ),
        teamMembers: state.teamMembers.copyWith(
          data: state.teamMembers.data.where((m) => m.id != memberId).toList(),
        ),
      );
      await Future.wait([fetchClients(force: true), fetchInvitations(force: true)]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> payInvoice({
    required String invoiceId,
    required String paymentMethod,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.payInvoice(
        invoiceId: invoiceId,
        paymentMethod: paymentMethod,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        fetchInvoices(force: true),
        fetchPayments(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> sendChatMessage({
    required dynamic receiverId,
    required String message,
  }) async {
    await _repo.sendChatMessage(
      receiverId: receiverId,
      message: message,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
    if (mounted) {
      await fetchChatMessages(receiverId.toString());
    }
  }
}

final caRepositoryProvider = Provider<CaRepository>((ref) {
  return CaRepository();
});

final caStateProvider =
    StateNotifierProvider<CaStateNotifier, CaState>((ref) {
  final repo = ref.watch(caRepositoryProvider);
  final account = ref.read(activeAccountProvider);
  final branchScope = ref.read(selectedShowroomScopeProvider);
  final notifier = CaStateNotifier(
    repo,
    accountKey: account.email.trim().toLowerCase(),
    branchScope: branchScope,
    onFinProAccessChanged: (visible) {
      ref.read(finProTopButtonVisibleProvider.notifier).state = visible;
    },
  );
  ref.listen<AccountModel>(activeAccountProvider, (_, next) {
    notifier.syncContext(
      accountKey: next.email,
      branchScope: ref.read(selectedShowroomScopeProvider),
    );
  });
  ref.listen<String>(selectedShowroomScopeProvider, (_, next) {
    notifier.syncContext(
      accountKey: ref.read(activeAccountProvider).email,
      branchScope: next,
    );
  });
  return notifier;
});
