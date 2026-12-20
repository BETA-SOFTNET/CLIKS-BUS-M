import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/marketing_models.dart';
import '../services/marketing_api_service.dart';

enum MarketingLoadStatus { initial, loading, loaded, error }

class MarketingResourceState<T> {
  final T data;
  final MarketingLoadStatus status;
  final String? error;

  const MarketingResourceState({
    required this.data,
    this.status = MarketingLoadStatus.initial,
    this.error,
  });

  bool get isLoading => status == MarketingLoadStatus.loading;
  bool get hasError => status == MarketingLoadStatus.error;
  bool get isLoaded => status == MarketingLoadStatus.loaded;

  MarketingResourceState<T> copyWith({
    T? data,
    MarketingLoadStatus? status,
    String? error,
    bool clearError = false,
  }) {
    return MarketingResourceState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class MarketingState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final Set<String> busyIds;
  final MarketingResourceState<List<MarketingCampaignModel>> campaigns;
  final MarketingResourceState<List<MarketingTemplateModel>> templates;
  final MarketingResourceState<List<MarketingAutomationModel>> automations;
  final MarketingResourceState<MarketingRoiAnalyticsModel> roiAnalytics;

  const MarketingState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isSubmitting = false,
    this.busyIds = const {},
    this.campaigns = const MarketingResourceState(data: []),
    this.templates = const MarketingResourceState(data: []),
    this.automations = const MarketingResourceState(data: []),
    this.roiAnalytics = const MarketingResourceState(
      data: MarketingRoiAnalyticsModel(),
    ),
  });

  factory MarketingState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return MarketingState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  MarketingState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    Set<String>? busyIds,
    MarketingResourceState<List<MarketingCampaignModel>>? campaigns,
    MarketingResourceState<List<MarketingTemplateModel>>? templates,
    MarketingResourceState<List<MarketingAutomationModel>>? automations,
    MarketingResourceState<MarketingRoiAnalyticsModel>? roiAnalytics,
  }) {
    return MarketingState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      busyIds: busyIds ?? this.busyIds,
      campaigns: campaigns ?? this.campaigns,
      templates: templates ?? this.templates,
      automations: automations ?? this.automations,
      roiAnalytics: roiAnalytics ?? this.roiAnalytics,
    );
  }

  int get totalSentCount =>
      campaigns.data.fold<int>(0, (sum, c) => sum + c.sentCount);

  int get activeAutomationsCount =>
      automations.data.where((a) => a.isActive).length;
}

final marketingApiServiceProvider = Provider<MarketingApiService>((ref) {
  return MarketingApiService();
});

final marketingStateProvider =
    StateNotifierProvider<MarketingStateNotifier, MarketingState>((ref) {
  final api = ref.watch(marketingApiServiceProvider);
  final activeAccount = ref.watch(activeAccountProvider);
  final selectedBranch = ref.watch(selectedShowroomScopeProvider);
  final accountKey = activeAccount.email.trim().toLowerCase();
  final branchScope = selectedBranch.trim().isEmpty
      ? 'All Showrooms'
      : selectedBranch.trim();

  final notifier = MarketingStateNotifier(
    api: api,
    accountKey: accountKey,
    branchScope: branchScope,
  );
  return notifier;
});

class MarketingStateNotifier extends StateNotifier<MarketingState> {
  final MarketingApiService api;
  int _generation = 0;

  MarketingStateNotifier({
    required this.api,
    required String accountKey,
    required String branchScope,
  }) : super(
          MarketingState.fresh(
            accountKey: accountKey,
            branchScope: branchScope,
            generation: 0,
          ),
        );

  String? get _accountEmail =>
      state.accountKey.isEmpty ? null : state.accountKey;
  String? get _branchId =>
      state.branchScope == 'All Showrooms' ? null : state.branchScope;

  void resetForContext({
    required String accountKey,
    required String branchScope,
  }) {
    _generation++;
    state = MarketingState.fresh(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: _generation,
    );
  }

  Future<void> loadAll() async {
    final gen = _generation;
    await Future.wait([
      loadCampaigns(expectedGen: gen),
      loadTemplates(expectedGen: gen),
      loadAutomations(expectedGen: gen),
      loadRoiAnalytics(expectedGen: gen),
    ]);
  }

  Future<void> loadCampaigns({int? expectedGen}) async {
    final gen = expectedGen ?? _generation;
    state = state.copyWith(
      campaigns: state.campaigns.copyWith(
        status: MarketingLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final list = await api.getCampaigns(
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        campaigns: MarketingResourceState(
          data: list,
          status: MarketingLoadStatus.loaded,
        ),
      );
    } on MarketingApiException catch (e) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        campaigns: state.campaigns.copyWith(
          status: MarketingLoadStatus.error,
          error: e.message,
        ),
      );
    }
  }

  Future<void> loadTemplates({int? expectedGen}) async {
    final gen = expectedGen ?? _generation;
    state = state.copyWith(
      templates: state.templates.copyWith(
        status: MarketingLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final list = await api.getTemplates(
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        templates: MarketingResourceState(
          data: list,
          status: MarketingLoadStatus.loaded,
        ),
      );
    } on MarketingApiException catch (e) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        templates: state.templates.copyWith(
          status: MarketingLoadStatus.error,
          error: e.message,
        ),
      );
    }
  }

  Future<void> loadAutomations({int? expectedGen}) async {
    final gen = expectedGen ?? _generation;
    state = state.copyWith(
      automations: state.automations.copyWith(
        status: MarketingLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final list = await api.getAutomations(
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        automations: MarketingResourceState(
          data: list,
          status: MarketingLoadStatus.loaded,
        ),
      );
    } on MarketingApiException catch (e) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        automations: state.automations.copyWith(
          status: MarketingLoadStatus.error,
          error: e.message,
        ),
      );
    }
  }

  Future<void> loadRoiAnalytics({int? expectedGen}) async {
    final gen = expectedGen ?? _generation;
    state = state.copyWith(
      roiAnalytics: state.roiAnalytics.copyWith(
        status: MarketingLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final model = await api.getROIAnalytics(
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        roiAnalytics: MarketingResourceState(
          data: model,
          status: MarketingLoadStatus.loaded,
        ),
      );
    } on MarketingApiException catch (e) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        roiAnalytics: state.roiAnalytics.copyWith(
          status: MarketingLoadStatus.error,
          error: e.message,
        ),
      );
    }
  }

  Future<MarketingCampaignModel> createCampaign(
    Map<String, dynamic> payload,
  ) async {
    if (state.isSubmitting) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Submission already in progress.',
      );
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await api.createCampaign(
        payload,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadCampaigns();
      await loadRoiAnalytics();
      return created;
    } finally {
      if (mounted) state = state.copyWith(isSubmitting: false);
    }
  }

  Future<MarketingCampaignModel> updateCampaign(
    String id,
    Map<String, dynamic> payload,
  ) async {
    if (state.isSubmitting) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Submission already in progress.',
      );
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await api.updateCampaign(
        id,
        payload,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadCampaigns();
      return updated;
    } finally {
      if (mounted) state = state.copyWith(isSubmitting: false);
    }
  }

  Future<void> deleteCampaign(String id) async {
    if (state.busyIds.contains(id)) return;
    state = state.copyWith(busyIds: {...state.busyIds, id});
    try {
      await api.deleteCampaign(
        id,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadCampaigns();
      await loadRoiAnalytics();
    } finally {
      if (mounted) {
        final next = {...state.busyIds}..remove(id);
        state = state.copyWith(busyIds: next);
      }
    }
  }

  Future<Map<String, dynamic>> launchCampaign(String id) async {
    if (state.busyIds.contains(id)) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Campaign launch already in progress.',
      );
    }
    state = state.copyWith(busyIds: {...state.busyIds, id});
    try {
      final res = await api.launchCampaign(
        id,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadCampaigns();
      await loadRoiAnalytics();
      return res;
    } finally {
      if (mounted) {
        final next = {...state.busyIds}..remove(id);
        state = state.copyWith(busyIds: next);
      }
    }
  }

  Future<MarketingTemplateModel> createTemplate(
    Map<String, dynamic> payload,
  ) async {
    if (state.isSubmitting) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Submission already in progress.',
      );
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await api.createTemplate(
        payload,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadTemplates();
      return created;
    } finally {
      if (mounted) state = state.copyWith(isSubmitting: false);
    }
  }

  Future<MarketingTemplateModel> updateTemplate(
    String id,
    Map<String, dynamic> payload,
  ) async {
    if (state.isSubmitting) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Submission already in progress.',
      );
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await api.updateTemplate(
        id,
        payload,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadTemplates();
      return updated;
    } finally {
      if (mounted) state = state.copyWith(isSubmitting: false);
    }
  }

  Future<void> deleteTemplate(String id) async {
    if (state.busyIds.contains(id)) return;
    state = state.copyWith(busyIds: {...state.busyIds, id});
    try {
      await api.deleteTemplate(
        id,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadTemplates();
    } finally {
      if (mounted) {
        final next = {...state.busyIds}..remove(id);
        state = state.copyWith(busyIds: next);
      }
    }
  }

  Future<MarketingAutomationModel> createAutomation(
    Map<String, dynamic> payload,
  ) async {
    if (state.isSubmitting) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Submission already in progress.',
      );
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await api.createAutomation(
        payload,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadAutomations();
      return created;
    } finally {
      if (mounted) state = state.copyWith(isSubmitting: false);
    }
  }

  Future<MarketingAutomationModel> updateAutomation(
    String id,
    Map<String, dynamic> payload,
  ) async {
    if (state.isSubmitting) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Submission already in progress.',
      );
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await api.updateAutomation(
        id,
        payload,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadAutomations();
      return updated;
    } finally {
      if (mounted) state = state.copyWith(isSubmitting: false);
    }
  }

  Future<void> deleteAutomation(String id) async {
    if (state.busyIds.contains(id)) return;
    state = state.copyWith(busyIds: {...state.busyIds, id});
    try {
      await api.deleteAutomation(
        id,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadAutomations();
    } finally {
      if (mounted) {
        final next = {...state.busyIds}..remove(id);
        state = state.copyWith(busyIds: next);
      }
    }
  }

  Future<void> toggleAutomation(String id) async {
    if (state.busyIds.contains(id)) return;
    state = state.copyWith(busyIds: {...state.busyIds, id});
    try {
      await api.toggleAutomation(
        id,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadAutomations();
    } finally {
      if (mounted) {
        final next = {...state.busyIds}..remove(id);
        state = state.copyWith(busyIds: next);
      }
    }
  }

  Future<Map<String, dynamic>> triggerAutomation(String id) async {
    if (state.busyIds.contains(id)) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Trigger execution already in progress.',
      );
    }
    state = state.copyWith(busyIds: {...state.busyIds, id});
    try {
      final res = await api.triggerAutomation(
        id,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      await loadAutomations();
      return res;
    } finally {
      if (mounted) {
        final next = {...state.busyIds}..remove(id);
        state = state.copyWith(busyIds: next);
      }
    }
  }

  Future<MarketingBulkSendResult> sendBulkEmail(
    Map<String, dynamic> payload,
  ) async {
    if (state.isSubmitting) {
      throw const MarketingApiException(
        statusCode: 409,
        message: 'Bulk email dispatch already in progress.',
      );
    }
    state = state.copyWith(isSubmitting: true);
    try {
      return await api.sendBulkEmail(
        payload,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
    } finally {
      if (mounted) state = state.copyWith(isSubmitting: false);
    }
  }
}
