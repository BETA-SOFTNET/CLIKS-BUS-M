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

    if (title == 'Bill-wise Profit' ||
        title == 'Discount Report' ||
        title == 'Item-wise Discount' ||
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

      if (title == 'Discount Report' || title == 'Item-wise Discount') {
        final rows = <ReportRowData>[];
        for (final inv in filtered) {
          final disc = safeReportDouble(
            inv['discount_amount'] ?? inv['discount'] ?? inv['total_discount'],
          );
          if (disc != null && disc > 0) {
            rows.add(
              ReportRowData(
                col1: (inv['invoice_number'] ?? inv['id'] ?? 'INV').toString(),
                col2: (inv['customer_name'] ?? 'Customer').toString(),
                date: safeReportDate(inv['invoice_date'] ?? inv['created_at']),
                amount: disc,
              ),
            );
          }
        }
        return ReportDataset(
          title: title,
          subtitle: subtitle,
          category: category,
          icon: icon,
          columns: const ['INVOICE #', 'CUSTOMER', 'DATE', 'DISCOUNT'],
          aboutChart:
              'Discount amounts extracted from GET /billing/invoices for $fromIso to $toIso.',
          rows: rows,
          unavailableReason: rows.isEmpty
              ? 'No discount fields or non-zero invoice discounts returned by GET /billing/invoices for this period.'
              : null,
        );
      }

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
            'Supplier procurement totals from GET /purchases/reports/suppliers.',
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
        final qty = safeReportDouble(e['quantity'] ?? e['qty'] ?? e['delta']);
        return ReportRowData(
          col1: (e['product_name'] ?? e['item_name'] ?? 'Item').toString(),
          col2: (e['movement_type'] ?? e['type'] ?? 'Movement').toString(),
          date: safeReportDate(e['created_at'] ?? e['date']),
          amount: qty,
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
      final stocks = await api.getStockSummary(
        accountEmail: _accountEmail,
        branchId: _branchId,
        forceRefresh: forceRefresh,
      );
      final rows = warehouses.map((w) {
        final wid = (w['id'] ?? '').toString();
        final wStocks = stocks.where(
          (s) => (s['warehouse_id'] ?? '').toString() == wid,
        );
        final qtySum = wStocks.fold<double>(
          0.0,
          (sum, s) => sum + (safeReportDouble(s['quantity'] ?? s['stock']) ?? 0),
        );
        return ReportRowData(
          col1: (w['name'] ?? 'Warehouse').toString(),
          col2: (w['location'] ?? w['city'] ?? 'Active').toString(),
          amount: safeReportDouble(w['capacity']) ?? qtySum,
        );
      }).toList();
      return ReportDataset(
        title: title,
        subtitle: subtitle,
        category: category,
        icon: icon,
        columns: const ['WAREHOUSE', 'LOCATION', 'UPDATED', 'CAPACITY / QTY'],
        aboutChart: 'Registered warehouses and stock totals from GET /warehouses and GET /stocks.',
        rows: rows,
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
        aboutChart: 'Live stock registry from GET /stocks & GET /products.',
        rows: rows,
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

    if (title == 'Payment Reports' ||
        title == 'Daily Book' ||
        title == 'All Transactions' ||
        title == 'Cash Flow Statement') {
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
