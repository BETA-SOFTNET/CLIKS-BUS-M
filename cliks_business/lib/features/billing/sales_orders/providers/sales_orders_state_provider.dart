import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/sales_order_models.dart';
import '../repositories/sales_orders_repository.dart';
import '../services/sales_orders_api_service.dart';

final salesOrdersApiServiceProvider = Provider<SalesOrdersApiService>((ref) {
  return SalesOrdersApiService();
});

final salesOrdersRepositoryProvider = Provider<SalesOrdersRepository>((ref) {
  return SalesOrdersRepository(api: ref.watch(salesOrdersApiServiceProvider));
});

@immutable
class SalesOrdersState {
  final String accountKey;
  final String? branchId;
  final List<SalesOrderModel> orders;
  final List<SalesOrderCustomerModel> customers;
  final List<SalesOrderProductModel> products;
  final bool isLoading;
  final bool isLoadingCatalogs;
  final bool isSubmitting;
  final Set<String> convertingOrderIds;
  final Set<String> deletingOrderIds;
  final String? errorMessage;
  final String? catalogErrorMessage;
  final String searchQuery;
  final String statusFilter;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final DateTime? lastLoadedAt;

  const SalesOrdersState({
    this.accountKey = '',
    this.branchId,
    this.orders = const [],
    this.customers = const [],
    this.products = const [],
    this.isLoading = false,
    this.isLoadingCatalogs = false,
    this.isSubmitting = false,
    this.convertingOrderIds = const {},
    this.deletingOrderIds = const {},
    this.errorMessage,
    this.catalogErrorMessage,
    this.searchQuery = '',
    this.statusFilter = 'all',
    this.dateFrom,
    this.dateTo,
    this.lastLoadedAt,
  });

  SalesOrdersState copyWith({
    String? accountKey,
    String? branchId,
    bool clearBranchId = false,
    List<SalesOrderModel>? orders,
    List<SalesOrderCustomerModel>? customers,
    List<SalesOrderProductModel>? products,
    bool? isLoading,
    bool? isLoadingCatalogs,
    bool? isSubmitting,
    Set<String>? convertingOrderIds,
    Set<String>? deletingOrderIds,
    String? errorMessage,
    bool clearError = false,
    String? catalogErrorMessage,
    bool clearCatalogError = false,
    String? searchQuery,
    String? statusFilter,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool clearDateRange = false,
    DateTime? lastLoadedAt,
  }) {
    return SalesOrdersState(
      accountKey: accountKey ?? this.accountKey,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      orders: orders ?? this.orders,
      customers: customers ?? this.customers,
      products: products ?? this.products,
      isLoading: isLoading ?? this.isLoading,
      isLoadingCatalogs: isLoadingCatalogs ?? this.isLoadingCatalogs,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      convertingOrderIds: convertingOrderIds ?? this.convertingOrderIds,
      deletingOrderIds: deletingOrderIds ?? this.deletingOrderIds,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      catalogErrorMessage:
          clearCatalogError ? null : (catalogErrorMessage ?? this.catalogErrorMessage),
      searchQuery: searchQuery ?? this.searchQuery,
      statusFilter: statusFilter ?? this.statusFilter,
      dateFrom: clearDateRange ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDateRange ? null : (dateTo ?? this.dateTo),
      lastLoadedAt: lastLoadedAt ?? this.lastLoadedAt,
    );
  }

  List<SalesOrderModel> get filteredOrders {
    final q = searchQuery.trim().toLowerCase();
    final st = statusFilter.trim().toLowerCase();

    return orders.where((order) {
      if (st.isNotEmpty && st != 'all') {
        if (order.normalizedStatus != st) return false;
      }

      if (dateFrom != null && order.orderDate != null) {
        final fromOnly = DateTime(dateFrom!.year, dateFrom!.month, dateFrom!.day);
        final ordOnly = DateTime(
          order.orderDate!.year,
          order.orderDate!.month,
          order.orderDate!.day,
        );
        if (ordOnly.isBefore(fromOnly)) return false;
      }

      if (dateTo != null && order.orderDate != null) {
        final toOnly = DateTime(dateTo!.year, dateTo!.month, dateTo!.day);
        final ordOnly = DateTime(
          order.orderDate!.year,
          order.orderDate!.month,
          order.orderDate!.day,
        );
        if (ordOnly.isAfter(toOnly)) return false;
      }

      if (q.isNotEmpty) {
        final inNo = order.orderNumber.toLowerCase().contains(q);
        final inCust = order.customerName.toLowerCase().contains(q);
        final inNotes = order.notes.toLowerCase().contains(q);
        final inItems = order.items.any((it) => it.name.toLowerCase().contains(q));
        if (!inNo && !inCust && !inNotes && !inItems) return false;
      }

      return true;
    }).toList();
  }

  double get pendingValue => orders
      .where((o) => !o.isCancelled && !o.isDelivered && !o.isConverted)
      .fold(0.0, (sum, o) => sum + o.grandTotal);

  int get activeOrdersCount =>
      orders.where((o) => !o.isCancelled && !o.isDelivered && !o.isConverted).length;

  int get confirmedCount => orders.where((o) => o.isConfirmed).length;

  double get completedValue => orders
      .where((o) => o.isDelivered || o.isConverted)
      .fold(0.0, (sum, o) => sum + o.grandTotal);

  int get completedCount =>
      orders.where((o) => o.isDelivered || o.isConverted).length;

  SalesOrderReportSummary get reportSummary => SalesOrderReportSummary.fromOrders(orders);
}

class SalesOrdersStateNotifier extends StateNotifier<SalesOrdersState> {
  final Ref _ref;
  final SalesOrdersRepository _repo;
  int _generation = 0;

  SalesOrdersStateNotifier(this._ref, this._repo)
      : super(
          SalesOrdersState(
            accountKey: _normalizeEmail(_ref.read(activeAccountProvider).email),
            branchId: SalesOrdersApiService.sanitizeBranchId(
              _ref.read(selectedShowroomScopeProvider),
            ),
          ),
        ) {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      final prevEmail = _normalizeEmail(prev?.email);
      final nextEmail = _normalizeEmail(next.email);
      if (prevEmail != nextEmail) {
        _handleContextSwitch(
          accountKey: nextEmail,
          branchId: SalesOrdersApiService.sanitizeBranchId(
            _ref.read(selectedShowroomScopeProvider),
          ),
        );
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      final prevBranch = SalesOrdersApiService.sanitizeBranchId(prev);
      final nextBranch = SalesOrdersApiService.sanitizeBranchId(next);
      if (prevBranch != nextBranch) {
        _handleContextSwitch(
          accountKey: _normalizeEmail(_ref.read(activeAccountProvider).email),
          branchId: nextBranch,
        );
      }
    });

    Future.microtask(() {
      if (mounted) loadAll(force: true);
    });
  }

  static String _normalizeEmail(String? email) => (email ?? '').trim().toLowerCase();

  void _handleContextSwitch({
    required String accountKey,
    required String? branchId,
  }) {
    if (!mounted) return;
    _generation++;
    state = SalesOrdersState(
      accountKey: accountKey,
      branchId: branchId,
      isLoading: true,
      searchQuery: state.searchQuery,
      statusFilter: state.statusFilter,
    );
    loadAll(force: true);
  }

  Future<void> loadAll({bool force = false}) async {
    if (!mounted) return;
    final gen = _generation;
    final accountKey = _normalizeEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesOrdersApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    if (!force && state.lastLoadedAt != null && !state.isLoading) {
      return;
    }

    state = state.copyWith(
      accountKey: accountKey,
      branchId: branchId,
      clearBranchId: branchId == null,
      isLoading: true,
      clearError: true,
    );

    try {
      final orders = await _repo.fetchOrders(
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;

      state = state.copyWith(
        orders: orders,
        isLoading: false,
        lastLoadedAt: DateTime.now(),
        clearError: true,
      );
    } on SalesOrdersApiException catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load sales orders: $e',
      );
    }

    if (!mounted || _generation != gen) return;
    await ensureCatalogsLoaded(force: force, expectedGeneration: gen);
  }

  Future<void> ensureCatalogsLoaded({
    bool force = false,
    int? expectedGeneration,
  }) async {
    if (!mounted) return;
    final gen = expectedGeneration ?? _generation;
    if (!force && state.customers.isNotEmpty && state.products.isNotEmpty) {
      return;
    }

    final accountKey = _normalizeEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesOrdersApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isLoadingCatalogs: true, clearCatalogError: true);

    List<SalesOrderCustomerModel> customers = state.customers;
    List<SalesOrderProductModel> products = state.products;
    String? catErr;

    try {
      customers = await _repo.fetchCustomers(
        accountEmail: accountKey,
        branchId: branchId,
      );
    } catch (e) {
      catErr = e.toString();
    }

    if (!mounted || _generation != gen) return;

    try {
      products = await _repo.fetchProducts(
        accountEmail: accountKey,
        branchId: branchId,
      );
    } catch (e) {
      catErr ??= e.toString();
    }

    if (!mounted || _generation != gen) return;
    state = state.copyWith(
      customers: customers,
      products: products,
      isLoadingCatalogs: false,
      catalogErrorMessage: catErr,
      clearCatalogError: catErr == null,
    );
  }

  Future<SalesOrderModel> createOrder(SalesOrderModel draft) async {
    if (state.isSubmitting) {
      throw const SalesOrdersApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_SUBMIT',
        message: 'Order submission is already in progress.',
      );
    }

    final gen = _generation;
    final accountKey = _normalizeEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesOrdersApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final created = await _repo.createOrder(
        order: draft,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return created;

      // Refresh full list to stay in sync with server-generated IDs/order_number.
      try {
        final refreshed = await _repo.fetchOrders(
          accountEmail: accountKey,
          branchId: branchId,
        );
        if (mounted && _generation == gen) {
          state = state.copyWith(
            orders: refreshed,
            isSubmitting: false,
            lastLoadedAt: DateTime.now(),
          );
          return created;
        }
      } catch (_) {}

      if (mounted && _generation == gen) {
        state = state.copyWith(
          orders: [created, ...state.orders],
          isSubmitting: false,
        );
      }
      return created;
    } catch (e) {
      if (mounted && _generation == gen) {
        state = state.copyWith(isSubmitting: false);
      }
      rethrow;
    }
  }

  Future<SalesOrderModel> updateOrder(SalesOrderModel updated) async {
    if (state.isSubmitting) {
      throw const SalesOrdersApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_SUBMIT',
        message: 'Order update is already in progress.',
      );
    }

    final gen = _generation;
    final accountKey = _normalizeEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesOrdersApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final saved = await _repo.updateOrder(
        order: updated,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return saved;

      try {
        final refreshed = await _repo.fetchOrders(
          accountEmail: accountKey,
          branchId: branchId,
        );
        if (mounted && _generation == gen) {
          state = state.copyWith(
            orders: refreshed,
            isSubmitting: false,
            lastLoadedAt: DateTime.now(),
          );
          return saved;
        }
      } catch (_) {}

      if (mounted && _generation == gen) {
        final nextOrders = state.orders
            .map((o) => o.id == saved.id ? saved : o)
            .toList();
        state = state.copyWith(orders: nextOrders, isSubmitting: false);
      }
      return saved;
    } catch (e) {
      if (mounted && _generation == gen) {
        state = state.copyWith(isSubmitting: false);
      }
      rethrow;
    }
  }

  Future<void> deleteOrder(String orderId) async {
    if (state.deletingOrderIds.contains(orderId)) return;

    final gen = _generation;
    final accountKey = _normalizeEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesOrdersApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(
      deletingOrderIds: {...state.deletingOrderIds, orderId},
      clearError: true,
    );

    try {
      await _repo.deleteOrder(
        orderId: orderId,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;

      final remaining = state.orders.where((o) => o.id != orderId).toList();
      final nextDeleting = Set<String>.from(state.deletingOrderIds)..remove(orderId);
      state = state.copyWith(
        orders: remaining,
        deletingOrderIds: nextDeleting,
      );
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextDeleting = Set<String>.from(state.deletingOrderIds)..remove(orderId);
        state = state.copyWith(deletingOrderIds: nextDeleting);
      }
      rethrow;
    }
  }

  Future<SalesOrderConversionResult> convertToInvoice(SalesOrderModel order) async {
    if (order.isConverted) {
      throw const SalesOrdersApiException(
        statusCode: 400,
        errorCode: 'ALREADY_CONVERTED',
        message: 'This sales order has already been converted to an invoice.',
      );
    }
    if (order.isCancelled) {
      throw const SalesOrdersApiException(
        statusCode: 400,
        errorCode: 'CANCELLED_ORDER',
        message: 'Cancelled orders cannot be converted to an invoice.',
      );
    }
    if (state.convertingOrderIds.contains(order.id)) {
      throw const SalesOrdersApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_CONVERSION',
        message: 'Conversion is already in progress for this order.',
      );
    }

    final gen = _generation;
    final accountKey = _normalizeEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesOrdersApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(
      convertingOrderIds: {...state.convertingOrderIds, order.id},
      clearError: true,
    );

    try {
      final res = await _repo.convertOrderToInvoice(
        orderId: order.id,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return res;

      final nextConverting = Set<String>.from(state.convertingOrderIds)
        ..remove(order.id);
      final updatedOrders = state.orders.map((o) {
        if (o.id == order.id) {
          return o.copyWith(
            status: res.status.isNotEmpty ? res.status : 'converted',
            convertedInvoiceId: res.invoiceId.isNotEmpty ? res.invoiceId : o.convertedInvoiceId,
            convertedInvoiceNumber: res.invoiceNumber.isNotEmpty
                ? res.invoiceNumber
                : o.convertedInvoiceNumber,
          );
        }
        return o;
      }).toList();

      state = state.copyWith(
        orders: updatedOrders,
        convertingOrderIds: nextConverting,
      );

      // Re-sync cleanly in the background so server-computed fields are current.
      try {
        final refreshed = await _repo.fetchOrders(
          accountEmail: accountKey,
          branchId: branchId,
        );
        if (mounted && _generation == gen) {
          state = state.copyWith(orders: refreshed, lastLoadedAt: DateTime.now());
        }
      } catch (_) {}

      return res;
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextConverting = Set<String>.from(state.convertingOrderIds)
          ..remove(order.id);
        state = state.copyWith(convertingOrderIds: nextConverting);
      }
      rethrow;
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setStatusFilter(String status) {
    state = state.copyWith(statusFilter: status);
  }

  void setDateRange(DateTime? from, DateTime? to) {
    state = state.copyWith(
      dateFrom: from,
      dateTo: to,
      clearDateRange: from == null && to == null,
    );
  }

  void clearFilters() {
    state = state.copyWith(
      searchQuery: '',
      statusFilter: 'all',
      clearDateRange: true,
    );
  }
}

final salesOrdersStateProvider =
    StateNotifierProvider<SalesOrdersStateNotifier, SalesOrdersState>((ref) {
  return SalesOrdersStateNotifier(ref, ref.watch(salesOrdersRepositoryProvider));
});
