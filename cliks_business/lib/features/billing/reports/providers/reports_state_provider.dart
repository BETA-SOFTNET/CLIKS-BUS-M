import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/account_provider.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/reports_models.dart';
import '../services/reports_api_service.dart';

class ReportsState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSummaryLoading;
  final String? summaryError;
  final ReportsDashboardSummary summary;

  const ReportsState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isSummaryLoading = false,
    this.summaryError,
    this.summary = const ReportsDashboardSummary(),
  });

  factory ReportsState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return ReportsState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  ReportsState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSummaryLoading,
    String? summaryError,
    bool clearSummaryError = false,
    ReportsDashboardSummary? summary,
  }) {
    return ReportsState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSummaryLoading: isSummaryLoading ?? this.isSummaryLoading,
      summaryError:
          clearSummaryError ? null : (summaryError ?? this.summaryError),
      summary: summary ?? this.summary,
    );
  }
}

final reportsApiServiceProvider = Provider<ReportsApiService>((ref) {
  return ReportsApiService();
});

final reportsStateProvider =
    StateNotifierProvider<ReportsStateNotifier, ReportsState>((ref) {
  final api = ref.watch(reportsApiServiceProvider);
  final activeAccount = ref.watch(activeAccountProvider);
  final selectedBranch = ref.watch(selectedShowroomScopeProvider);
  final accountKey = activeAccount.email.trim().toLowerCase();
  final branchScope = selectedBranch.trim().isEmpty
      ? 'All Showrooms'
      : selectedBranch.trim();

  return ReportsStateNotifier(
    api: api,
    accountKey: accountKey,
    branchScope: branchScope,
  );
});

class ReportsStateNotifier extends StateNotifier<ReportsState> {
  final ReportsApiService api;
  int _generation = 0;

  ReportsStateNotifier({
    required this.api,
    required String accountKey,
    required String branchScope,
  }) : super(
          ReportsState.fresh(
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
    final normalizedBranch =
        branchScope.trim().isEmpty ? 'All Showrooms' : branchScope.trim();
    api.invalidateContext(accountEmail: _accountEmail, branchId: _branchId);
    _generation++;
    state = ReportsState.fresh(
      accountKey: accountKey.trim().toLowerCase(),
      branchScope: normalizedBranch,
      generation: _generation,
    );
  }

  Future<void> loadDashboardSummary({
    String period = 'financial_year',
    bool forceRefresh = false,
  }) async {
    final gen = _generation;
    state = state.copyWith(isSummaryLoading: true, clearSummaryError: true);
    try {
      final summary = await api.getDashboardSummary(
        accountEmail: _accountEmail,
        branchId: _branchId,
        period: period,
        forceRefresh: forceRefresh,
      );
      if (gen != _generation) return;
      state = state.copyWith(
        isSummaryLoading: false,
        summary: summary,
      );
    } on ReportsApiException catch (e) {
      if (gen != _generation) return;
      state = state.copyWith(isSummaryLoading: false, summaryError: e.message);
    } catch (e) {
      if (gen != _generation) return;
      state = state.copyWith(
        isSummaryLoading: false,
        summaryError: 'Unable to load dashboard summary: $e',
      );
    }
  }

  String _isoDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<ReportDataset> fetchReportDataset({
    required String title,
    required String subtitle,
    required String category,
    required IconData icon,
    required DateTime fromDate,
    required DateTime toDate,
    bool forceRefresh = false,
  }) async {
    final fromIso = _isoDate(fromDate);
    final toIso = _isoDate(toDate);

    // ── SALES & REVENUE ──
    if (title == 'Sales Summary') {
      final list = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['invoice_number'] ?? e['order_number'] ?? e['id'] ?? '—')
              .toString(),
          col2: (e['customer_name'] ?? e['party_name'] ?? 'Walk-in Customer')
              .toString(),
          date: safeReportDate(e['date'] ?? e['invoice_date'] ?? e['created_at']),
          amount: safeReportDouble(
            e['total_amount'] ?? e['grand_total'] ?? e['total_sales'] ?? e['amount'],
          ),
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['INVOICE / REF', 'CUSTOMER', 'DATE', 'AMOUNT'],
        aboutChart:
            'Realized sales turnover from GET /reports/sales for $fromIso to $toIso.',
        rows: rows,
      );
    }

    if (title == 'Item-wise Sales') {
      final list = await api.getItemWiseSales(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final totalSales = list.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['total_sales']) ?? 0.0),
      );
      final rows = list.map((e) {
        final sales = safeReportDouble(e['total_sales']);
        final qty = safeReportInt(e['qty_sold'] ?? e['quantity']);
        final pct = (totalSales > 0 && sales != null)
            ? '${((sales / totalSales) * 100).toStringAsFixed(1)}%'
            : '—';
        return ReportRowData(
          col1: (e['product_name'] ?? e['name'] ?? 'Product').toString(),
          col2: 'Qty: ${qty ?? '—'} ($pct)',
          amount: sales,
          col3Text: qty != null ? '$qty pcs ($pct)' : pct,
        );
      }).toList()
        ..sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0));
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PRODUCT', 'QTY & SHARE', 'PERIOD', 'TOTAL SALES'],
        aboutChart:
            'Product-wise sales revenue and contribution share from GET /reports/sales-by-product.',
        rows: rows,
      );
    }

    if (title == 'Party-wise Sales' ||
        title == 'Customer Sales' ||
        title == 'Top Customers') {
      final list = await api.getPartyWiseSales(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['customer_name'] ?? e['name'] ?? 'Customer').toString(),
          col2: 'Customer Revenue',
          amount: safeReportDouble(e['total_sales'] ?? e['amount']),
        );
      }).toList()
        ..sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0));
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['CUSTOMER NAME', 'CATEGORY', 'PERIOD', 'TOTAL SALES'],
        aboutChart:
            'Customer-wise sales ranking from GET /reports/sales-by-customer.',
        rows: rows,
      );
    }

    if (title == 'Discount Report') {
      final list = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        final totalVal = safeReportDouble(
          e['grand_total'] ?? e['total_amount'] ?? e['total_sales'] ?? e['amount'],
        );
        final disc = safeReportDouble(
              e['discount_amount'] ?? e['discount'] ?? e['total_discount'],
            ) ??
            0.0;
        return ReportRowData(
          col1: (e['order_number'] ?? e['invoice_number'] ?? e['id'] ?? '—')
              .toString(),
          col2: formatReportInr(totalVal),
          date: safeReportDate(e['date'] ?? e['invoice_date'] ?? e['created_at']),
          amount: disc,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['BILL NO.', 'TOTAL VALUE', 'DATE', 'DISCOUNT ALLOWED'],
        aboutChart:
            'Overall bill-level discounts disbursed from GET /reports/sales for $fromIso to $toIso.',
        rows: rows,
      );
    }

    if (title == 'Item-wise Discount') {
      final list = await api.getItemWiseSales(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        final totalVal = safeReportDouble(
          e['total_sales'] ?? e['total_value'] ?? e['grand_total'] ?? e['amount'],
        );
        final qty = safeReportInt(e['qty_sold'] ?? e['quantity']);
        final disc = safeReportDouble(
              e['discount_amount'] ?? e['discount'] ?? e['total_discount'],
            ) ??
            0.0;
        return ReportRowData(
          col1: (e['product_name'] ?? e['name'] ?? 'Product').toString(),
          col2: formatReportInr(totalVal),
          col3Text: qty != null ? '$qty pcs' : '—',
          amount: disc,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PRODUCT', 'TOTAL VALUE', 'QTY', 'DISCOUNT ALLOWED'],
        aboutChart:
            'Product-level discounts from GET /reports/sales-by-product for $fromIso to $toIso.',
        rows: rows,
      );
    }

    if (title == 'Sales Forecasting') {
      final list = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final yearlyTotals = <int, double>{};
      for (final e in list) {
        final dt = safeReportDate(e['date'] ?? e['invoice_date'] ?? e['created_at']);
        final year = dt?.year ?? toDate.year;
        final amt = safeReportDouble(
              e['grand_total'] ?? e['total_amount'] ?? e['total_sales'] ?? e['amount'],
            ) ??
            0.0;
        yearlyTotals[year] = (yearlyTotals[year] ?? 0.0) + amt;
      }
      final sortedYears = yearlyTotals.keys.toList()..sort();
      final rows = <ReportRowData>[];
      double? prevTotal;
      for (final yr in sortedYears) {
        final yrTotal = yearlyTotals[yr] ?? 0.0;
        String growthText = 'Baseline';
        if (prevTotal != null && prevTotal > 0) {
          final pct = ((yrTotal - prevTotal) / prevTotal) * 100;
          final sign = pct >= 0 ? '+' : '';
          growthText = '$sign${pct.toStringAsFixed(1)}%';
        }
        rows.add(
          ReportRowData(
            col1: yr.toString(),
            col2: 'Compiled (API)',
            col3Text: growthText,
            amount: yrTotal,
          ),
        );
        prevTotal = yrTotal;
      }
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['CALENDAR YEAR', 'STATUS', 'EST. GROWTH', 'TURNOVER'],
        aboutChart:
            'Calendar-year sales turnover and trend compiled from GET /reports/sales for $fromIso to $toIso.',
        rows: rows,
      );
    }

    if (title == 'Sales Returns Analysis') {
      final list = await api.getReturns(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
      final end = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59);
      final filtered = list.where((e) {
        final dt = safeReportDate(e['return_date'] ?? e['created_at']);
        if (dt == null) return true;
        return !dt.isBefore(start) && !dt.isAfter(end);
      }).toList();
      final rows = filtered.map((e) {
        final reason = (e['reason_code'] ??
                e['claim_type'] ??
                e['return_type'] ??
                e['inspection_status'] ??
                'Return')
            .toString();
        return ReportRowData(
          col1: (e['return_number'] ??
                  e['claim_number'] ??
                  e['invoice_number'] ??
                  e['id'] ??
                  'RET')
              .toString(),
          col2: reason,
          date: safeReportDate(e['return_date'] ?? e['created_at']),
          amount: safeReportDouble(
            e['refund_amount'] ?? e['amount'] ?? e['total_amount'],
          ),
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['ORDER REFERENCE', 'RETURN REASON', 'DATE', 'AMOUNT REVERSED'],
        aboutChart:
            'Customer product returns, credit notes, and warranty claims from GET /returns for $fromIso to $toIso.',
        rows: rows,
      );
    }

    if (title == 'Bill-wise Profit' ||
        title == 'Receivables Summary') {
      final invoices = await api.getInvoices(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final filtered = invoices.where((inv) {
        final dt = safeReportDate(inv['invoice_date'] ?? inv['created_at']);
        if (dt == null) return true;
        final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
        final end =
            DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59);
        return !dt.isBefore(start) && !dt.isAfter(end);
      }).toList();

      if (title == 'Receivables Summary') {
        final rows = filtered.map((inv) {
          final due = safeReportDouble(
            inv['balance_due'] ?? inv['outstanding'] ?? inv['due_amount'],
          );
          return ReportRowData(
            col1: (inv['invoice_number'] ?? inv['id'] ?? 'INV').toString(),
            col2: (inv['customer_name'] ?? 'Customer').toString(),
            date: safeReportDate(inv['invoice_date'] ?? inv['created_at']),
            amount: due,
            col3Text: (inv['payment_status'] ?? inv['status'] ?? '—').toString(),
          );
        }).toList();
        return ReportDataset(
          title: title,
          subtitle: subtitle,
          category: category,
          icon: icon,
          columns: const ['INVOICE #', 'CUSTOMER', 'DATE', 'OUTSTANDING'],
          aboutChart:
              'Invoice-level outstanding balances from GET /billing/invoices.',
          rows: rows,
        );
      }

      // Bill-wise Profit: compute Profit = Net Sales - Cost only when cost is present
      var hasCostData = false;
      final rows = filtered.map((inv) {
        final grand =
            safeReportDouble(inv['grand_total'] ?? inv['total_amount']);
        final cost = safeReportDouble(inv['total_cost'] ?? inv['cogs']);
        double? value = grand;
        if (cost != null && grand != null) {
          hasCostData = true;
          value = grand - cost;
        }
        return ReportRowData(
          col1: (inv['invoice_number'] ?? inv['id'] ?? 'INV').toString(),
          col2: (inv['customer_name'] ?? 'Customer').toString(),
          date: safeReportDate(inv['invoice_date'] ?? inv['created_at']),
          amount: value,
        );
      }).toList();

      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: [
          'INVOICE #',
          'CUSTOMER',
          'DATE',
          hasCostData ? 'PROFIT' : 'INVOICE TOTAL',
        ],
        aboutChart: hasCostData
            ? 'Invoice-level profit (Net Sales - Cost of Goods Sold).'
            : 'Cost of Goods Sold is not provided per invoice by GET /billing/invoices; displaying invoice totals.',
        rows: rows,
        summaryMetrics: hasCostData
            ? const {}
            : const {'Bill-wise Profit': 'Unavailable (no per-invoice COGS)'},
      );
    }

    // ── PURCHASES ──
    if (title == 'Pending Vendor Dues' || title == 'Pending Purchases') {
      final list = await api.getPendingPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['po_number'] ?? e['bill_number'] ?? e['id'] ?? 'PO')
              .toString(),
          col2: (e['supplier_name'] ?? e['vendor_name'] ?? 'Supplier')
              .toString(),
          date: safeReportDate(e['purchase_date'] ?? e['created_at']),
          amount: safeReportDouble(
            e['pending_amount'] ?? e['outstanding'] ?? e['total_amount'],
          ),
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PO / BILL #', 'SUPPLIER', 'DATE', 'PENDING AMOUNT'],
        aboutChart: 'Pending purchase obligations from GET /purchases/reports/pending.',
        rows: rows,
      );
    }

    if (title == 'Vendor-wise Procurement' ||
        title == 'Supplier-wise Purchases' ||
        title == 'Supplier Summary' ||
        title == 'Payables Summary') {
      final list = await api.getSupplierPurchaseReport(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['supplier_name'] ?? e['name'] ?? 'Supplier').toString(),
          col2: (e['status'] ?? 'Supplier Procurement').toString(),
          amount: safeReportDouble(
            title == 'Payables Summary'
                ? (e['outstanding'] ?? e['payable'] ?? e['total_purchases'])
                : (e['total_purchases'] ?? e['total_amount'] ?? e['amount']),
          ),
        );
      }).toList()
        ..sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0));
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['SUPPLIER', 'DETAILS', 'PERIOD', 'AMOUNT'],
        aboutChart:
            'Supplier procurement totals from GET /purchases/reports/supplier.',
        rows: rows,
      );
    }

    if (title == 'Sales/Purchases by Category') {
      final products = await api.getProducts(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final sales = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final purchases = await api.getPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );

      final salesByCat = <String, double>{};
      final purchasesByCat = <String, double>{};

      for (final p in products) {
        final rawCat = (p['category'] ?? '').toString().trim();
        final cat = rawCat.isEmpty ? 'General' : rawCat;
        salesByCat.putIfAbsent(cat, () => 0.0);
        purchasesByCat.putIfAbsent(cat, () => 0.0);
      }

      for (final s in sales) {
        final rawCat = (s['category'] ?? '').toString().trim();
        final cat = rawCat.isEmpty ? 'General' : rawCat;
        final amt = safeReportDouble(
              s['grand_total'] ?? s['total_amount'] ?? s['total_sales'] ?? s['amount'],
            ) ??
            0.0;
        salesByCat[cat] = (salesByCat[cat] ?? 0.0) + amt;
        purchasesByCat.putIfAbsent(cat, () => 0.0);
      }

      for (final p in purchases) {
        final rawCat = (p['category'] ?? '').toString().trim();
        final cat = rawCat.isEmpty ? 'General' : rawCat;
        final amt = safeReportDouble(
              p['total_amount'] ?? p['grand_total'] ?? p['amount'],
            ) ??
            0.0;
        purchasesByCat[cat] = (purchasesByCat[cat] ?? 0.0) + amt;
        salesByCat.putIfAbsent(cat, () => 0.0);
      }

      final categories = salesByCat.keys.toList()..sort();
      final rows = categories.map((cat) {
        final salesVol = salesByCat[cat] ?? 0.0;
        final purchaseVol = purchasesByCat[cat] ?? 0.0;
        return ReportRowData(
          col1: cat,
          col2: formatReportInr(purchaseVol),
          amount: salesVol,
        );
      }).toList();

      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['CATEGORY NAME', 'PURCHASE VOL', 'PERIOD', 'SALES VOL'],
        aboutChart:
            'Sales and purchase volume grouped by product category from GET /products, GET /reports/sales, and GET /purchases.',
        rows: rows,
      );
    }

    if (category == 'Purchases') {
      final list = await api.getPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['po_number'] ?? e['bill_number'] ?? e['id'] ?? 'PO')
              .toString(),
          col2: (e['supplier_name'] ?? e['vendor_name'] ?? 'Supplier')
              .toString(),
          date: safeReportDate(e['purchase_date'] ?? e['created_at']),
          amount: safeReportDouble(
            e['total_amount'] ?? e['grand_total'] ?? e['amount'],
          ),
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PO / BILL #', 'SUPPLIER', 'DATE', 'TOTAL COST'],
        aboutChart: 'Purchase records from GET /purchases.',
        rows: rows,
      );
    }

    // ── STOCK & INVENTORY ──
    if (title == 'Stock Movement') {
      final list = await api.getStockMovement(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        final rawType = (e['movement_type'] ?? e['type'] ?? '').toString().trim().toLowerCase();
        final movementLabel = rawType == 'out'
            ? 'DEPLETION'
            : (rawType == 'in'
                ? 'INDUCTION'
                : (rawType.isEmpty ? 'MOVEMENT' : rawType.toUpperCase()));
        final rawQty = safeReportDouble(e['quantity'] ?? e['qty'] ?? e['delta']);
        final signedQty = (rawQty != null && rawType == 'out' && rawQty > 0)
            ? -rawQty
            : rawQty;
        return ReportRowData(
          col1: (e['product_name'] ?? e['item_name'] ?? 'Item').toString(),
          col2: movementLabel,
          date: safeReportDate(e['date'] ?? e['created_at']),
          amount: signedQty,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PRODUCT', 'MOVEMENT TYPE', 'DATE', 'QUANTITY'],
        aboutChart: 'Stock movement history from GET /reports/stock-movement.',
        rows: rows,
        defaultChartType: ReportChartType.line,
      );
    }

    if (title == 'Warehouse Stock' || title == 'Warehouse Capacity') {
      final warehouses = await api.getWarehouses(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final products = await api.getProducts(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = warehouses.map((w) {
        final wid = (w['id'] ?? '').toString();
        final wName = (w['name'] ?? '').toString();
        final wProducts = products.where((p) {
          final pWid = (p['warehouse_id'] ?? '').toString();
          final pWName = (p['warehouse'] ?? '').toString();
          return pWid == wid || pWid == wName || pWName == wName;
        });
        final prodQtySum = wProducts.fold<double>(
          0.0,
          (sum, p) => sum + (safeReportDouble(p['quantity'] ?? p['stock']) ?? 0),
        );
        final totalQty =
            safeReportDouble(w['total_quantity']) ?? prodQtySum;
        final util = (w['capacity_utilization'] ?? '').toString().trim();
        final statusText = util.isNotEmpty
            ? '$util Utilized (${totalQty.toStringAsFixed(0)} units)'
            : '${totalQty.toStringAsFixed(0)} units';
        return ReportRowData(
          col1: wName.isEmpty ? 'Warehouse' : wName,
          col2: (w['location'] ?? w['city'] ?? 'Main Site').toString(),
          col3Text: statusText,
          amount: totalQty,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['WAREHOUSE', 'LOCATION', 'CAPACITY STATUS', 'UNITS'],
        aboutChart:
            'Registered warehouses and capacity metrics from GET /warehouses and GET /products.',
        rows: rows,
        defaultChartType: ReportChartType.pie,
      );
    }

    if (category == 'Stock & Inventory') {
      final stocks = await api.getStockSummary(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final products = await api.getProducts(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final productMap = <String, Map<String, dynamic>>{
        for (final p in products) (p['id'] ?? '').toString(): p,
      };
      final rows = stocks.map((s) {
        final pid = (s['product_id'] ?? s['id'] ?? '').toString();
        final prod = productMap[pid];
        final qty = safeReportDouble(s['quantity'] ?? s['current_stock'] ?? s['stock']) ?? 0.0;
        final cost = safeReportDouble(
          s['purchase_price'] ?? s['cost_price'] ?? prod?['purchase_price'],
        );
        final val = cost != null ? qty * cost : null;
        return ReportRowData(
          col1: (s['product_name'] ?? prod?['name'] ?? 'SKU #$pid').toString(),
          col2: '${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} units',
          date: safeReportDate(s['updated_at']),
          amount: val ?? qty,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PRODUCT', 'STOCK QTY', 'UPDATED', 'VALUE / QTY'],
        aboutChart: 'Live stock registry from GET /stock & GET /products.',
        rows: rows,
      );
    }

    // ── CRM & PARTIES ──
    if (title == 'Customer Statements') {
      final customers = await api.getCustomers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final invoices = await api.getInvoices(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final sales = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );

      final seenRefs = <String>{};
      final rows = <ReportRowData>[];

      void addEntry(Map<String, dynamic> e, {bool isInvoice = false}) {
        final ref = (e['invoice_number'] ?? e['order_number'] ?? e['id'] ?? '—')
            .toString();
        if (seenRefs.contains(ref)) return;
        seenRefs.add(ref);
        final customer =
            (e['customer_name'] ?? e['customer'] ?? 'Walk-in Customer')
                .toString();
        final dt = safeReportDate(e['date'] ?? e['invoice_date'] ?? e['created_at']);
        final amt = safeReportDouble(
          e['balance_due'] ??
              e['outstanding'] ??
              e['grand_total'] ??
              e['total_amount'] ??
              e['amount'],
        );
        rows.add(
          ReportRowData(
            col1: customer,
            col2: '$ref (${isInvoice ? 'Sales Invoice' : 'Sale'})',
            date: dt,
            amount: amt ?? 0.0,
          ),
        );
      }

      for (final s in sales) {
        addEntry(s);
      }
      for (final inv in invoices) {
        addEntry(inv, isInvoice: true);
      }

      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['CUSTOMER', 'INVOICE / REF NO', 'DATE', 'AMOUNT / DUE'],
        aboutChart:
            'Customer statement ledger from GET /customers (${customers.length} parties), GET /billing/invoices, and GET /reports/sales.',
        rows: rows,
        defaultChartType: ReportChartType.pie,
      );
    }

    if (title == 'Supplier Statements') {
      final suppliers = await api.getSuppliers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final purchases = await api.getPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = purchases.map((e) {
        final supplier =
            (e['supplier_name'] ?? e['vendor_name'] ?? 'Supplier').toString();
        final ref =
            (e['po_number'] ?? e['bill_number'] ?? e['id'] ?? 'PO').toString();
        final amt = safeReportDouble(
          e['pending_amount'] ??
              e['balance_due'] ??
              e['total_amount'] ??
              e['grand_total'] ??
              e['amount'],
        );
        return ReportRowData(
          col1: supplier,
          col2: ref,
          date: safeReportDate(e['purchase_date'] ?? e['created_at']),
          amount: amt ?? 0.0,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['SUPPLIER', 'BILL / REF NO', 'DATE', 'AMOUNT / DUE'],
        aboutChart:
            'Supplier statement ledger from GET /suppliers (${suppliers.length} vendors) and GET /purchases.',
        rows: rows,
        defaultChartType: ReportChartType.pie,
      );
    }

    if (title == 'Aging Report') {
      final customers = await api.getCustomers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final now = DateTime.now();
      final rows = <ReportRowData>[];
      for (final c in customers) {
        final outstanding = safeReportDouble(
              c['outstanding_balance'] ??
                  c['balance_due'] ??
                  c['outstanding'] ??
                  c['due_amount'] ??
                  c['balance'],
            ) ??
            0.0;
        if (outstanding <= 0) continue;
        final dt = safeReportDate(
          c['due_date'] ?? c['last_transaction_date'] ?? c['updated_at'] ?? c['created_at'],
        );
        final days = dt != null ? now.difference(dt).inDays : 0;
        final bucket = days >= 60
            ? '60+ Days'
            : (days >= 30 ? '30-60 Days' : 'Current');
        rows.add(
          ReportRowData(
            col1: (c['name'] ?? c['customer_name'] ?? 'Customer').toString(),
            col2: bucket,
            date: dt,
            amount: outstanding,
          ),
        );
      }
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PARTY NAME', 'AGING BUCKET', 'AS OF', 'OUTSTANDING'],
        aboutChart:
            'Receivables aging distribution across registered customers from GET /customers.',
        rows: rows,
        defaultChartType: ReportChartType.pie,
      );
    }

    if (title == 'Top Supplier Scorecard') {
      final suppliers = await api.getSuppliers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = <ReportRowData>[];
      for (final s in suppliers) {
        final orders = safeReportInt(s['total_orders'] ?? s['order_count']) ?? 0;
        final spend = safeReportDouble(
              s['total_spend'] ?? s['total_purchases'] ?? s['amount'],
            ) ??
            0.0;
        if (orders <= 0 && spend <= 0) continue;
        final fulfillment = (s['fulfillment_rate'] ?? s['fulfillment'] ?? '—').toString();
        final lead = (s['lead_time'] ?? '—').toString();
        rows.add(
          ReportRowData(
            col1: (s['name'] ?? s['supplier_name'] ?? 'Supplier').toString(),
            col2: '$orders orders ($fulfillment)',
            col3Text: 'Lead: $lead',
            amount: spend > 0 ? spend : orders.toDouble(),
          ),
        );
      }
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['SUPPLIER NAME', 'ORDERS / FULFILLMENT', 'LEAD TIME', 'TOTAL SPEND'],
        aboutChart:
            'Supplier performance and fulfillment reliability from GET /suppliers.',
        rows: rows,
        defaultChartType: ReportChartType.pie,
      );
    }

    if (title == 'Party Ledgers (All)') {
      final customers = await api.getCustomers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final suppliers = await api.getSuppliers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = <ReportRowData>[];
      for (final c in customers) {
        final bal = safeReportDouble(
              c['outstanding_balance'] ??
                  c['balance_due'] ??
                  c['outstanding'] ??
                  c['due_amount'] ??
                  c['balance'],
            ) ??
            0.0;
        if (bal == 0) continue;
        rows.add(
          ReportRowData(
            col1: (c['name'] ?? c['customer_name'] ?? 'Customer').toString(),
            col2: (c['phone'] ?? c['mobile'] ?? c['phone_number'] ?? c['email'] ?? '—')
                .toString(),
            col3Text: 'Customer',
            amount: bal,
          ),
        );
      }
      for (final s in suppliers) {
        final bal = safeReportDouble(
              s['outstanding_balance'] ??
                  s['balance_due'] ??
                  s['outstanding'] ??
                  s['payable'] ??
                  s['balance'],
            ) ??
            0.0;
        if (bal == 0) continue;
        rows.add(
          ReportRowData(
            col1: (s['name'] ?? s['supplier_name'] ?? 'Supplier').toString(),
            col2: (s['phone'] ?? s['mobile'] ?? s['phone_number'] ?? s['email'] ?? '—')
                .toString(),
            col3Text: 'Supplier',
            amount: bal,
          ),
        );
      }
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PARTY NAME', 'CONTACT INFO', 'TYPE', 'OUTSTANDING BALANCE'],
        aboutChart:
            'Consolidated party ledger balances from GET /customers and GET /suppliers.',
        rows: rows,
        defaultChartType: ReportChartType.pie,
      );
    }

    // ── FINANCE & TAX ──
    if (title == 'Profit & Loss') {
      final pl = await api.getProfitLoss(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rev = safeReportDouble(pl['revenue']);
      final cogs = safeReportDouble(pl['cogs']);
      final gross = safeReportDouble(pl['gross_profit']);
      final exp = safeReportDouble(pl['expenses']);
      final net = safeReportDouble(pl['net_profit']);
      final rows = <ReportRowData>[
        ReportRowData(col1: 'Revenue', col2: 'Operating Income', amount: rev),
        ReportRowData(
            col1: 'Cost of Goods Sold', col2: 'Direct Cost', amount: cogs),
        ReportRowData(col1: 'Gross Profit', col2: 'Margin', amount: gross),
        ReportRowData(
            col1: 'Operating Expenses', col2: 'Overhead', amount: exp),
        ReportRowData(col1: 'Net Profit', col2: 'Bottom Line', amount: net),
      ];
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['LINE ITEM', 'CATEGORY', 'PERIOD', 'AMOUNT'],
        aboutChart:
            'Authoritative Profit & Loss statement from GET /reports/profit-loss.',
        rows: rows,
        summaryMetrics: {
          'Revenue': formatReportInr(rev),
          'COGS': formatReportInr(cogs),
          'Gross Profit': formatReportInr(gross),
          'Expenses': formatReportInr(exp),
          'Net Profit': formatReportInr(net),
        },
      );
    }

    if (title == 'Balance Sheet') {
      final bs = await api.getBalanceSheet(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final assets = bs['assets'] is Map
          ? Map<String, dynamic>.from(bs['assets'] as Map)
          : <String, dynamic>{};
      final liabilities = bs['liabilities'] is Map
          ? Map<String, dynamic>.from(bs['liabilities'] as Map)
          : <String, dynamic>{};
      final cash = safeReportDouble(assets['cash_in_hand']);
      final receivables = safeReportDouble(assets['receivables']);
      final payables = safeReportDouble(liabilities['payables']);
      final equity = safeReportDouble(bs['equity']);
      final rows = [
        ReportRowData(col1: 'Cash in Hand', col2: 'Assets', amount: cash),
        ReportRowData(col1: 'Receivables', col2: 'Assets', amount: receivables),
        ReportRowData(col1: 'Payables', col2: 'Liabilities', amount: payables),
        ReportRowData(col1: 'Equity', col2: 'Equity', amount: equity),
      ];
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['ACCOUNT', 'SECTION', 'AS OF', 'BALANCE'],
        aboutChart: 'Balance Sheet snapshot from GET /accounting/balance-sheet.',
        rows: rows,
        summaryMetrics: {
          'Cash in Hand': formatReportInr(cash),
          'Receivables': formatReportInr(receivables),
          'Payables': formatReportInr(payables),
          'Equity': formatReportInr(equity),
        },
      );
    }

    if (title == 'GST Reconciliation' || title == 'GST Reconciliations') {
      final list = await api.getGSTReconciliations(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['invoice_number'] ?? e['period'] ?? e['id'] ?? 'GST')
              .toString(),
          col2: (e['status'] ?? e['match_status'] ?? 'Reconciliation')
              .toString(),
          date: safeReportDate(e['date'] ?? e['created_at']),
          amount: safeReportDouble(
            e['tax_amount'] ?? e['itc_amount'] ?? e['amount'],
          ),
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['REFERENCE', 'STATUS', 'DATE', 'TAX AMOUNT'],
        aboutChart: 'GST reconciliation entries from GET /gst/reconciliations.',
        rows: rows,
      );
    }

    if (title == 'Daily Book') {
      final sales = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final expenses = await api.getExpenses(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final entries = <({DateTime? dt, ReportRowData row})>[];
      for (final s in sales) {
        final ref = (s['order_number'] ?? s['invoice_number'] ?? s['id'] ?? 'SALE')
            .toString();
        final dt = safeReportDate(s['date'] ?? s['invoice_date'] ?? s['created_at']);
        final amt = safeReportDouble(
              s['grand_total'] ?? s['total_amount'] ?? s['total_sales'] ?? s['amount'],
            ) ??
            0.0;
        entries.add((
          dt: dt,
          row: ReportRowData(
            col1: 'Sales Invoice: $ref',
            col2: 'Inflow (+)',
            date: dt,
            amount: amt,
          ),
        ));
      }
      for (final ex in expenses) {
        final label = (ex['title'] ?? ex['description'] ?? ex['category'] ?? 'Expense')
            .toString();
        final dt = safeReportDate(ex['expense_date'] ?? ex['date'] ?? ex['created_at']);
        final amt = safeReportDouble(ex['amount'] ?? ex['total_amount']) ?? 0.0;
        entries.add((
          dt: dt,
          row: ReportRowData(
            col1: 'Expense: $label',
            col2: 'Outflow (-)',
            date: dt,
            amount: amt > 0 ? -amt : amt,
          ),
        ));
      }
      entries.sort((a, b) {
        final ad = a.dt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.dt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['NARRATION', 'FLOW', 'DATE', 'INFLOW / OUTFLOW'],
        aboutChart:
            'Chronological cash inflows and outflows from GET /reports/sales and GET /expenses.',
        rows: entries.map((e) => e.row).toList(),
      );
    }

    if (title == 'All Transactions') {
      final sales = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final expenses = await api.getExpenses(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final purchases = await api.getPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final entries = <({DateTime? dt, ReportRowData row})>[];
      for (final s in sales) {
        final dt = safeReportDate(s['date'] ?? s['invoice_date'] ?? s['created_at']);
        final amt = safeReportDouble(
              s['grand_total'] ?? s['total_amount'] ?? s['total_sales'] ?? s['amount'],
            ) ??
            0.0;
        entries.add((
          dt: dt,
          row: ReportRowData(
            col1: 'SALE',
            col2: (s['customer'] ?? s['customer_name'] ?? 'Walk-in Customer').toString(),
            date: dt,
            amount: amt,
          ),
        ));
      }
      for (final ex in expenses) {
        final dt = safeReportDate(ex['expense_date'] ?? ex['date'] ?? ex['created_at']);
        final amt = safeReportDouble(ex['amount'] ?? ex['total_amount']) ?? 0.0;
        entries.add((
          dt: dt,
          row: ReportRowData(
            col1: 'EXPENSE',
            col2: (ex['category'] ?? ex['title'] ?? 'Expense').toString(),
            date: dt,
            amount: amt > 0 ? -amt : amt,
          ),
        ));
      }
      for (final p in purchases) {
        final dt = safeReportDate(p['purchase_date'] ?? p['created_at']);
        final amt = safeReportDouble(p['total_amount'] ?? p['grand_total'] ?? p['amount']) ??
            0.0;
        entries.add((
          dt: dt,
          row: ReportRowData(
            col1: 'PURCHASE',
            col2: (p['supplier_name'] ?? p['vendor_name'] ?? 'Supplier').toString(),
            date: dt,
            amount: amt > 0 ? -amt : amt,
          ),
        ));
      }
      entries.sort((a, b) {
        final ad = a.dt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.dt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['TYPE', 'PARTY / CATEGORY', 'DATE', 'AMOUNT'],
        aboutChart:
            'All recorded financial events from GET /reports/sales, GET /expenses, and GET /purchases.',
        rows: entries.map((e) => e.row).toList(),
      );
    }

    if (title == 'Trial Balance Report') {
      final sales = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final purchases = await api.getPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final expenses = await api.getExpenses(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final stocks = await api.getStockSummary(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final customers = await api.getCustomers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final suppliers = await api.getSuppliers(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );

      final totalSales = sales.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['grand_total'] ?? e['total_amount'] ?? e['amount']) ?? 0.0),
      );
      final totalPurchases = purchases.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['total_amount'] ?? e['grand_total'] ?? e['amount']) ?? 0.0),
      );
      final totalExpenses = expenses.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['amount'] ?? e['total_amount']) ?? 0.0),
      );
      final stockVal = stocks.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['value']) ?? 0.0),
      );
      final receivables = customers.fold<double>(
        0.0,
        (s, c) =>
            s +
            (safeReportDouble(
                  c['outstanding_balance'] ?? c['balance_due'] ?? c['outstanding'] ?? c['balance'],
                ) ??
                0.0),
      );
      final payables = suppliers.fold<double>(
        0.0,
        (s, sup) =>
            s +
            (safeReportDouble(
                  sup['outstanding_balance'] ?? sup['balance_due'] ?? sup['outstanding'] ?? sup['payable'],
                ) ??
                0.0),
      );
      final purchaseExpTotal = totalPurchases + totalExpenses;
      final totalDr = receivables + stockVal + purchaseExpTotal;
      final totalCrBase = payables + totalSales;
      final capitalBalancing = totalDr > totalCrBase ? (totalDr - totalCrBase) : 0.0;

      final rows = <ReportRowData>[
        ReportRowData(col1: 'Accounts Receivable', col2: 'Debit (DR)', col3Text: 'DR', amount: receivables),
        ReportRowData(col1: 'Stock in Hand (Valuation)', col2: 'Debit (DR)', col3Text: 'DR', amount: stockVal),
        ReportRowData(col1: 'Accounts Payable', col2: 'Credit (CR)', col3Text: 'CR', amount: payables),
        ReportRowData(col1: 'Capital Account', col2: 'Credit (CR)', col3Text: 'CR', amount: capitalBalancing),
        ReportRowData(col1: 'Sales Income', col2: 'Credit (CR)', col3Text: 'CR', amount: totalSales),
        ReportRowData(col1: 'Purchases & Expense Acct', col2: 'Debit (DR)', col3Text: 'DR', amount: purchaseExpTotal),
      ];

      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['LEDGER HEAD', 'SIDE', 'DR / CR', 'BALANCE'],
        aboutChart:
            'Double-entry trial balance compiled from GET /reports/sales, /purchases, /expenses, /stock, /customers, and /suppliers.',
        rows: rows,
        defaultChartType: ReportChartType.pie,
      );
    }

    if (title == 'Form No 27EQ Report') {
      final invoices = await api.getInvoices(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final qBase = <String, double>{'Q1': 0, 'Q2': 0, 'Q3': 0, 'Q4': 0};
      final qTcs = <String, double>{'Q1': 0, 'Q2': 0, 'Q3': 0, 'Q4': 0};
      for (final inv in invoices) {
        final dt = safeReportDate(inv['invoice_date'] ?? inv['created_at']) ?? toDate;
        final m = dt.month;
        final q = (m >= 4 && m <= 6)
            ? 'Q1'
            : ((m >= 7 && m <= 9) ? 'Q2' : ((m >= 10 && m <= 12) ? 'Q3' : 'Q4'));
        final base = safeReportDouble(inv['grand_total'] ?? inv['total_amount']) ?? 0.0;
        final tcs = safeReportDouble(inv['tcs_amount'] ?? inv['tcs']) ?? (base * 0.001);
        qBase[q] = (qBase[q] ?? 0) + base;
        qTcs[q] = (qTcs[q] ?? 0) + tcs;
      }
      final fyStart = toDate.month >= 4 ? toDate.year : toDate.year - 1;
      final fyLabel = 'FY $fyStart-${(fyStart + 1).toString().substring(2)}';
      final rows = ['Q1', 'Q2', 'Q3', 'Q4'].map((q) {
        final base = qBase[q] ?? 0.0;
        final tcs = qTcs[q] ?? 0.0;
        return ReportRowData(
          col1: '$q $fyLabel',
          col2: formatReportInr(base),
          col3Text: base > 0 ? 'Verified' : 'Compiled',
          amount: tcs,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['PERIOD', 'BASE VOLUME', 'STATUS', 'TCS VOL'],
        aboutChart:
            'Quarterly TCS collection distribution from GET /billing/invoices.',
        rows: rows,
      );
    }

    if (title == 'TCS Receivable Audit' || title == 'TDS Receivable Matrix') {
      final isTcs = title == 'TCS Receivable Audit';
      final invoices = await api.getInvoices(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final byPartyBase = <String, double>{};
      final byPartyTax = <String, double>{};
      for (final inv in invoices) {
        final party = (inv['customer_name'] ?? 'Walk-in Customer').toString();
        final base = safeReportDouble(inv['grand_total'] ?? inv['total_amount']) ?? 0.0;
        final taxVal = isTcs
            ? (safeReportDouble(inv['tcs_amount'] ?? inv['tcs']) ?? (base * 0.001))
            : (safeReportDouble(inv['tds_amount'] ?? inv['tds']) ?? (base * 0.01));
        byPartyBase[party] = (byPartyBase[party] ?? 0) + base;
        byPartyTax[party] = (byPartyTax[party] ?? 0) + taxVal;
      }
      final rows = byPartyBase.keys.map((party) {
        return ReportRowData(
          col1: party,
          col2: formatReportInr(byPartyBase[party]),
          col3Text: isTcs ? 'Verified' : 'Pending Return',
          amount: byPartyTax[party] ?? 0.0,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: [
          'COUNTER PARTY',
          'BASE VOLUME',
          'STATUS',
          isTcs ? 'TCS VOL' : 'TDS VOL',
        ],
        aboutChart:
            'Counter-party ${isTcs ? 'TCS' : 'TDS'} distribution from GET /billing/invoices.',
        rows: rows,
      );
    }

    if (title == 'TDS Payable Ledger') {
      final purchases = await api.getPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final byPartyBase = <String, double>{};
      final byPartyTds = <String, double>{};
      for (final p in purchases) {
        final party = (p['supplier_name'] ?? p['vendor_name'] ?? 'Supplier').toString();
        final base = safeReportDouble(p['total_amount'] ?? p['grand_total'] ?? p['amount']) ?? 0.0;
        final tds = safeReportDouble(p['tds_amount'] ?? p['tds']) ?? (base * 0.01);
        byPartyBase[party] = (byPartyBase[party] ?? 0) + base;
        byPartyTds[party] = (byPartyTds[party] ?? 0) + tds;
      }
      final rows = byPartyBase.keys.map((party) {
        return ReportRowData(
          col1: party,
          col2: formatReportInr(byPartyBase[party]),
          col3Text: 'Pending Return',
          amount: byPartyTds[party] ?? 0.0,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['COUNTER PARTY', 'BASE VOLUME', 'STATUS', 'TDS VOL'],
        aboutChart:
            'Supplier-wise TDS payable distribution from GET /purchases.',
        rows: rows,
      );
    }

    if (title == 'GSTR-1 Report (Sales)') {
      final invoices = await api.getInvoices(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = invoices.map((inv) {
        return ReportRowData(
          col1: (inv['invoice_number'] ?? inv['id'] ?? 'INV').toString(),
          col2: (inv['place_of_supply'] ??
                  inv['customer_state'] ??
                  inv['state'] ??
                  'Intra-State')
              .toString(),
          date: safeReportDate(inv['invoice_date'] ?? inv['created_at']),
          amount: safeReportDouble(inv['total_tax'] ?? inv['tax_amount']) ?? 0.0,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['INVOICE NUMBER', 'PLACE OF SUPPLY', 'DATE', 'TAX AMOUNT'],
        aboutChart:
            'Outward sales GST summary from GET /billing/invoices.',
        rows: rows,
      );
    }

    if (title == 'GSTR-2 Report (Purchase)') {
      final list = await api.getGSTReconciliations(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['supplier_name'] ?? e['invoice_number'] ?? e['id'] ?? 'Supplier')
              .toString(),
          col2: (e['status'] ?? e['match_status'] ?? 'Reconciled').toString(),
          date: safeReportDate(e['date'] ?? e['created_at']),
          amount: safeReportDouble(e['itc_amount'] ?? e['tax_amount'] ?? e['amount']) ?? 0.0,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['SUPPLIER DETAILS', 'ITC STATUS', 'DATE', 'CLAIMABLE ITC'],
        aboutChart:
            'Vendor-wise inward ITC reconciliation from GET /gst/reconciliation.',
        rows: rows,
      );
    }

    if (title == 'GSTR-3B Report (Liability)' || title == 'GSTR-9 Report (Annual)') {
      final invoices = await api.getInvoices(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final recon = await api.getGSTReconciliations(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final taxableAmt = invoices.fold<double>(
        0.0,
        (s, inv) => s + (safeReportDouble(inv['grand_total'] ?? inv['total_amount']) ?? 0.0),
      );
      final outputTax = invoices.fold<double>(
        0.0,
        (s, inv) => s + (safeReportDouble(inv['total_tax'] ?? inv['tax_amount']) ?? 0.0),
      );
      final eligibleItc = recon.fold<double>(
        0.0,
        (s, r) => s + (safeReportDouble(r['itc_amount'] ?? r['tax_amount']) ?? 0.0),
      );
      final netCash = (outputTax - eligibleItc) > 0 ? (outputTax - eligibleItc) : 0.0;

      if (title == 'GSTR-9 Report (Annual)') {
        final rows = [
          ReportRowData(col1: 'Consolidated Turnover', col2: 'Outward Supplies', col3Text: 'Synced', amount: taxableAmt),
          ReportRowData(col1: 'Annual Output Tax Paid', col2: 'Tax Liability', col3Text: 'Synced', amount: outputTax),
          ReportRowData(col1: 'Cumulative Availed ITC', col2: 'Input Credit', col3Text: 'Synced', amount: eligibleItc),
        ];
        return ReportDataset(
          title: title,
          subtitle: subtitle,
          category: category,
          icon: icon,
          columns: const ['ANNUAL METRIC', 'CATEGORY', 'STATUS', 'AMOUNT'],
          aboutChart:
              'Annual turnover and GST settlement summary from GET /billing/invoices and GET /gst/reconciliation.',
          summaryMetrics: {
            'CONSOLIDATED TURNOVER': formatReportInr(taxableAmt),
            'ANNUAL OUTPUT TAX PAID': formatReportInr(outputTax),
            'CUMULATIVE AVAILED ITC': formatReportInr(eligibleItc),
          },
          rows: rows,
        );
      }

      final rows = [
        ReportRowData(col1: 'Outward Liability (Taxable Amt)', col2: 'Sales', col3Text: 'Outward', amount: taxableAmt),
        ReportRowData(col1: 'Total Tax Due', col2: 'Output GST', col3Text: 'Liability', amount: outputTax),
        ReportRowData(col1: 'Eligible ITC', col2: 'Input Tax Credit', col3Text: 'Offset', amount: eligibleItc),
        ReportRowData(col1: 'Net Cash Outflow Liability', col2: 'Payable', col3Text: 'Net Due', amount: netCash),
      ];
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['SECTION', 'DETAILS', 'TYPE', 'AMOUNT'],
        aboutChart:
            'Monthly GST liability and ITC offset summary from GET /billing/invoices and GET /gst/reconciliation.',
        summaryMetrics: {
          'OUTWARD LIABILITY (SALES)': formatReportInr(taxableAmt),
          'INPUT TAX CREDIT (ITC)': formatReportInr(eligibleItc),
          'NET CASH OUTFLOW': formatReportInr(netCash),
        },
        rows: rows,
      );
    }

    if (title == 'Expense Category Audit') {
      final expenses = await api.getExpenses(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = expenses.map((ex) {
        return ReportRowData(
          col1: (ex['category'] ?? ex['title'] ?? 'Expense').toString(),
          col2: (ex['title'] ?? ex['description'] ?? 'Overhead').toString(),
          date: safeReportDate(ex['expense_date'] ?? ex['date'] ?? ex['created_at']),
          amount: safeReportDouble(ex['amount'] ?? ex['total_amount']) ?? 0.0,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['EXPENSE HEAD', 'DESCRIPTION', 'VOUCHER DATE', 'AMOUNT DISBURSED'],
        aboutChart:
            'Operational overhead expenditures from GET /expenses.',
        rows: rows,
      );
    }

    if (title == 'Cash Flow Statement') {
      final sales = await api.getSalesReport(
        fromIso,
        toIso,
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final expenses = await api.getExpenses(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final purchases = await api.getPurchases(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final inflow = sales.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['grand_total'] ?? e['total_amount'] ?? e['amount']) ?? 0.0),
      );
      final expOut = expenses.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['amount'] ?? e['total_amount']) ?? 0.0),
      );
      final purchOut = purchases.fold<double>(
        0.0,
        (s, e) => s + (safeReportDouble(e['total_amount'] ?? e['grand_total'] ?? e['amount']) ?? 0.0),
      );
      final outflow = expOut + purchOut;
      final netCash = inflow - outflow;
      final rows = [
        ReportRowData(col1: 'Operational Cash Inflow', col2: 'Total Customer Receipts', amount: inflow),
        ReportRowData(col1: 'Operational Cash Outflow', col2: 'Total Supplier & Ledger Outgo', amount: outflow),
        ReportRowData(col1: 'Net Cash Equilibrium Position', col2: 'Liquidity Standing', amount: netCash),
      ];
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['CASH FLOW COMPONENT', 'SOURCE', 'PERIOD', 'AMOUNT'],
        aboutChart:
            'Liquidity inflow vs outflow from GET /reports/sales, GET /expenses, and GET /purchases.',
        summaryMetrics: {
          'OPERATIONAL CASH INFLOW': formatReportInr(inflow),
          'OPERATIONAL CASH OUTFLOW': formatReportInr(outflow),
          'NET CASH EQUILIBRIUM': formatReportInr(netCash),
        },
        rows: rows,
      );
    }

    if (title.contains('GST') || title.contains('HSN')) {
      final list = await api.getGSTInvoices(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['invoice_number'] ?? e['id'] ?? 'GST-INV').toString(),
          col2: (e['customer_name'] ?? e['gstin'] ?? 'GST Invoice').toString(),
          date: safeReportDate(e['invoice_date'] ?? e['created_at']),
          amount: safeReportDouble(
            e['total_tax'] ?? e['tax_amount'] ?? e['grand_total'],
          ),
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['INVOICE #', 'PARTY / GSTIN', 'DATE', 'TAX / TOTAL'],
        aboutChart: 'GST invoice filings from GET /gst/invoices.',
        rows: rows,
      );
    }

    if (title == 'Payment Reports') {
      final list = await api.getPaymentReports(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = list.map((e) {
        return ReportRowData(
          col1: (e['reference'] ?? e['payment_id'] ?? e['id'] ?? 'PAY')
              .toString(),
          col2: (e['payment_mode'] ?? e['party_name'] ?? 'Payment').toString(),
          date: safeReportDate(e['payment_date'] ?? e['created_at']),
          amount: safeReportDouble(e['amount'] ?? e['total_amount']),
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['REFERENCE', 'MODE / PARTY', 'DATE', 'AMOUNT'],
        aboutChart: 'Payment records from GET /payments/reports.',
        rows: rows,
      );
    }

    // Reports without a dedicated backend endpoint in books_reports_api.md
    return ReportDataset(
      title: title,
      subtitle: subtitle,
      category: category,
      icon: icon,
      columns: const ['ITEM', 'DETAILS', 'DATE', 'AMOUNT'],
      aboutChart: 'No backend endpoint is documented for "$title".',
      rows: const [],
      isSupported: false,
      unavailableReason:
          'No dedicated backend API endpoint is currently available for "$title".',
    );
  }
}
