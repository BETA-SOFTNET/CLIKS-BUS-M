import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum ReportVizView { tabular, graph, dualSplit }

enum ReportChartType { bar, line, pie }

class ReportRowData {
  final String col1;
  final String col2;
  final DateTime date;
  final double amount;
  final String? col3Text;

  const ReportRowData({
    required this.col1,
    required this.col2,
    required this.date,
    required this.amount,
    this.col3Text,
  });
}

class ReportDefinition {
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;
  final List<String> columns;
  final String aboutChart;
  final List<ReportRowData> rows;

  const ReportDefinition({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.columns,
    required this.aboutChart,
    required this.rows,
  });
}

String formatReportInr(double value) {
  final neg = value < 0;
  final abs = value.abs();
  final parts = abs.toStringAsFixed(0);
  var whole = parts;
  if (whole.length > 3) {
    final last3 = whole.substring(whole.length - 3);
    final rest = whole.substring(0, whole.length - 3);
    final buf = StringBuffer();
    for (int i = 0; i < rest.length; i++) {
      buf.write(rest[i]);
      final rem = rest.length - 1 - i;
      if (rem > 0 && rem % 2 == 0) buf.write(',');
    }
    whole = '${buf.toString()},$last3';
  }
  return '${neg ? '-' : ''}₹$whole';
}

ReportDefinition buildDynamicReportDefinition({
  required String title,
  required String subtitle,
  required String category,
  required IconData icon,
}) {
  final now = DateTime(2026, 12, 14);
  if (category == 'Sales & Revenue') {
    final rows = [
      ReportRowData(col1: 'MS--000006', col2: 'Walk-in Customer', date: DateTime(2026, 12, 14, 12, 24), amount: 1850),
      ReportRowData(col1: 'MS--000005', col2: 'ramani', date: DateTime(2026, 12, 14, 12, 12), amount: 275),
      ReportRowData(col1: 'MS--000004', col2: 'sdkhjcb', date: DateTime(2026, 12, 14, 12, 9), amount: 413),
      ReportRowData(col1: 'MS--000003', col2: 'Walk-in Customer', date: DateTime(2026, 12, 14, 10, 57), amount: 468),
      ReportRowData(col1: 'MS--000002', col2: 'ramani', date: DateTime(2026, 12, 14, 4, 53), amount: 4965),
      ReportRowData(col1: 'INV-000001', col2: 'ramani', date: DateTime(2026, 12, 12, 14, 42), amount: 124500),
      ReportRowData(col1: 'MS--000001', col2: 'sdkhjcb', date: DateTime(2026, 12, 9, 9, 43), amount: 11899),
      ReportRowData(col1: 'INV-162012', col2: 'ravinew2004', date: DateTime(2026, 11, 22, 16, 10), amount: 7200),
      ReportRowData(col1: 'INV-161998', col2: 'varshini', date: DateTime(2026, 10, 18, 11, 30), amount: 18400),
    ];
    return ReportDefinition(
      title: title,
      subtitle: subtitle,
      category: category,
      icon: icon,
      columns: title.contains('Item')
          ? const ['ITEM / SKU', 'CATEGORY', 'DATE', 'SALES VALUE']
          : const ['ORDER NUMBER', 'CUSTOMER', 'DATE', 'GRAND TOTAL'],
      aboutChart:
          'Tracks realized billing turnover from confirmed customer sales invoices across accounting periods. Bars highlight monthly revenue volume and seasonal peaks.',
      rows: title.contains('Item')
          ? [
              ReportRowData(col1: 'test for macos', col2: 'Electronics', date: DateTime(2026, 12, 14), amount: 4680),
              ReportRowData(col1: 'carrot (8 PCS)', col2: 'General', date: DateTime(2026, 12, 14), amount: 4208),
              ReportRowData(col1: 'new product cliks', col2: 'Footwear', date: DateTime(2026, 12, 12), amount: 15000),
              ReportRowData(col1: 'cooker (6 PCS)', col2: 'Electronics', date: DateTime(2026, 11, 20), amount: 786),
            ]
          : rows,
    );
  }

  if (category == 'Purchases') {
    return ReportDefinition(
      title: title,
      subtitle: subtitle,
      category: category,
      icon: icon,
      columns: const ['BILL / PO #', 'SUPPLIER', 'DATE', 'TOTAL COST'],
      aboutChart:
          'Tracks procurement spend across registered suppliers and purchase bills. Monthly trend reveals inventory restocking cycles.',
      rows: [
        ReportRowData(col1: 'PO-2026-014', col2: 'Apex Distributors', date: DateTime(2026, 12, 13), amount: 84500),
        ReportRowData(col1: 'PO-2026-013', col2: 'Metro Wholesale', date: DateTime(2026, 12, 10), amount: 42100),
        ReportRowData(col1: 'PO-2026-012', col2: 'Bharat Electronics', date: DateTime(2026, 11, 28), amount: 118900),
        ReportRowData(col1: 'PO-2026-011', col2: 'FreshFarm Agro', date: DateTime(2026, 10, 15), amount: 19400),
      ],
    );
  }

  if (category == 'Stock & Inventory') {
    return ReportDefinition(
      title: title,
      subtitle: subtitle,
      category: category,
      icon: icon,
      columns: const ['ITEM / WAREHOUSE', 'STATUS / QTY', 'UPDATED', 'VALUATION'],
      aboutChart:
          'Monitors current stock valuation, fast-moving SKUs, and reorder thresholds across active warehouses.',
      rows: [
        ReportRowData(col1: 'test for macos', col2: '192 pcs left', date: now, amount: 44928),
        ReportRowData(col1: 'new product cliks', col2: '50 pcs left', date: now, amount: 250000),
        ReportRowData(col1: 'carrot', col2: '840 pcs left', date: DateTime(2026, 11, 18), amount: 441840),
        ReportRowData(col1: 'cooker', col2: '96 pcs left', date: DateTime(2026, 10, 25), amount: 12576),
      ],
    );
  }

  if (category == 'CRM & Parties') {
    return ReportDefinition(
      title: title,
      subtitle: subtitle,
      category: category,
      icon: icon,
      columns: const ['PARTY / ACCOUNT', 'TYPE', 'LAST ACTIVITY', 'BALANCE'],
      aboutChart:
          'Highlights receivables, supplier payables, and party-level ledger concentration across top business accounts.',
      rows: [
        ReportRowData(col1: 'ramani', col2: 'Customer', date: DateTime(2026, 12, 14), amount: 129740),
        ReportRowData(col1: 'sdkhjcb', col2: 'Customer', date: DateTime(2026, 12, 14), amount: 12312),
        ReportRowData(col1: 'Apex Distributors', col2: 'Supplier', date: DateTime(2026, 12, 13), amount: 84500),
        ReportRowData(col1: 'varshini', col2: 'Customer', date: DateTime(2026, 11, 19), amount: 18400),
      ],
    );
  }

  return ReportDefinition(
    title: title,
    subtitle: subtitle,
    category: category,
    icon: icon,
    columns: const ['VOUCHER / HEAD', 'CATEGORY', 'DATE', 'AMOUNT'],
    aboutChart:
        'Summarizes statutory GST liabilities, ledger entries, and net operating performance across accounting periods.',
    rows: [
      ReportRowData(col1: 'Output CGST / SGST', col2: 'GSTR-1 Tax', date: DateTime(2026, 12, 14), amount: 24680),
      ReportRowData(col1: 'Input Tax Credit', col2: 'GSTR-3B ITC', date: DateTime(2026, 12, 10), amount: 15210),
      ReportRowData(col1: 'Cash & Bank Ledger', col2: 'Daybook', date: DateTime(2026, 11, 24), amount: 94500),
      ReportRowData(col1: 'Net Operating Margin', col2: 'P&L Summary', date: DateTime(2026, 10, 30), amount: 61200),
    ],
  );
}

class ReportViewerDialog extends StatefulWidget {
  final ReportDefinition report;

  const ReportViewerDialog({super.key, required this.report});

  @override
  State<ReportViewerDialog> createState() => _ReportViewerDialogState();
}

class _ReportViewerDialogState extends State<ReportViewerDialog> {
  static const Color _magenta = Color(0xFFD61F69);
  static const Color _magentaSoft = Color(0xFFFDF2F8);

  DateTime? _fromDate;
  DateTime? _toDate;
  ReportVizView _vizView = ReportVizView.dualSplit;
  ReportChartType _chartType = ReportChartType.bar;

  List<ReportRowData> get _filteredRows {
    return widget.report.rows.where((r) {
      if (_fromDate != null) {
        final start = DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day);
        if (r.date.isBefore(start)) return false;
      }
      if (_toDate != null) {
        final end = DateTime(_toDate!.year, _toDate!.month, _toDate!.day, 23, 59, 59);
        if (r.date.isAfter(end)) return false;
      }
      return true;
    }).toList();
  }

  List<double> _monthlySeries(List<ReportRowData> rows) {
    final buckets = List<double>.filled(12, 0.0);
    for (final r in rows) {
      final m = r.date.month - 1;
      if (m >= 0 && m < 12) buckets[m] += r.amount;
    }
    return buckets;
  }

  Map<String, double> _contributorBreakdown(List<ReportRowData> rows) {
    final map = <String, double>{};
    for (final r in rows) {
      map[r.col2] = (map[r.col2] ?? 0) + r.amount;
    }
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map<String, double>.fromEntries(sorted);
  }

  String _formatDateLabel(DateTime? dt) {
    if (dt == null) return 'dd/mm/yyyy';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  String _formatIsoDate(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  void _exportCsv(List<ReportRowData> rows) {
    final buf = StringBuffer()
      ..writeln(widget.report.columns.join(','));
    for (final r in rows) {
      buf.writeln('${r.col1},${r.col2},${_formatIsoDate(r.date)},${r.amount.toStringAsFixed(2)}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${widget.report.title} statement (${rows.length} rows) copied as CSV.'),
        backgroundColor: _magenta,
        behavior: SnackBarBehavior.floating,
        width: 380,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filteredRows;
    final total = rows.fold<double>(0.0, (s, r) => s + r.amount);
    final monthly = _monthlySeries(rows);
    final contributors = _contributorBreakdown(rows);

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 1020,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final isWide = box.maxWidth >= 780;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 18, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.report.title,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.report.subtitle,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF166534)),
                        ),
                      ),
                    ],
                  ),
                ),

                // Bounding Range Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.calendar, size: 13, color: _magenta),
                            SizedBox(width: 6),
                            Text('BOUNDING RANGE:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                          ],
                        ),
                        _datePickerChip(_fromDate, (picked) => setState(() => _fromDate = picked)),
                        const Text('TO', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8))),
                        _datePickerChip(_toDate, (picked) => setState(() => _toDate = picked)),
                        if (_fromDate != null || _toDate != null)
                          TextButton(
                            onPressed: () => setState(() {
                              _fromDate = null;
                              _toDate = null;
                            }),
                            child: const Text('Reset', style: TextStyle(fontSize: 11.5, color: _magenta, fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Visualization View Switcher
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('VISUALIZATION VIEW:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _vizChip('Tabular View', LucideIcons.table2, ReportVizView.tabular),
                            _vizChip('Integrated Graph', LucideIcons.barChart2, ReportVizView.graph),
                            _vizChip('Dual Split View', LucideIcons.columns2, ReportVizView.dualSplit),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: _vizView == ReportVizView.tabular
                        ? _buildTableCard(rows)
                        : _vizView == ReportVizView.graph
                            ? _buildChartCard(total, monthly, contributors, rows.length)
                            : isWide
                                ? Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 11,
                                        child: _buildChartCard(total, monthly, contributors, rows.length),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        flex: 10,
                                        child: _buildTableCard(rows),
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _buildChartCard(total, monthly, contributors, rows.length),
                                      const SizedBox(height: 14),
                                      _buildTableCard(rows),
                                    ],
                                  ),
                  ),
                ),

                // Footer
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF334155),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Close', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: () => _exportCsv(rows),
                        icon: const Icon(LucideIcons.download, size: 14),
                        label: const Text('Export Statement (CSV)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _magenta,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _datePickerChip(DateTime? dt, ValueChanged<DateTime?> onPicked) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: dt ?? DateTime(2026, 12, 14),
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (picked != null) onPicked(picked);
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _formatDateLabel(dt),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
            ),
            const SizedBox(width: 12),
            const Icon(LucideIcons.calendar, size: 13, color: Color(0xFF64748B)),
          ],
        ),
      ),
    );
  }

  Widget _vizChip(String label, IconData icon, ReportVizView view) {
    final active = _vizView == view;
    return InkWell(
      onTap: () => setState(() => _vizView = view),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? const Color(0xFFE2E8F0) : Colors.transparent),
          boxShadow: active
              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 1))]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: active ? _magenta : const Color(0xFF64748B)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: active ? _magenta : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartCard(
    double total,
    List<double> monthly,
    Map<String, double> contributors,
    int rowCount,
  ) {
    const pieColors = [
      Color(0xFFDB2777),
      Color(0xFF6366F1),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFF8B5CF6),
      Color(0xFF06B6D4),
      Color(0xFF94A3B8),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _magentaSoft, borderRadius: BorderRadius.circular(8)),
                child: Icon(widget.report.icon, size: 15, color: _magenta),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.report.title} Performance Trends',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    const Text(
                      'Monthly trends and turnover metrics',
                      style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _magentaSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFBCFE8)),
                ),
                child: Text(
                  'Total: ${formatReportInr(total)}',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _magenta),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _chartTypeBtn('Bar', LucideIcons.barChart2, ReportChartType.bar),
                    _chartTypeBtn('Line', LucideIcons.trendingUp, ReportChartType.line),
                    _chartTypeBtn('Pie', LucideIcons.pieChart, ReportChartType.pie),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_chartType == ReportChartType.pie)
            _buildPieAndContributors(contributors, total, pieColors)
          else
            SizedBox(
              height: 185,
              width: double.infinity,
              child: CustomPaint(
                painter: _chartType == ReportChartType.bar
                    ? _ReportBarChartPainter(values: monthly, accent: _magenta)
                    : _ReportLineChartPainter(values: monthly, accent: _magenta),
              ),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.info, size: 14, color: Color(0xFF64748B)),
                const SizedBox(width: 8),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(fontSize: 11, color: Color(0xFF475569), height: 1.4),
                      children: [
                        const TextSpan(text: 'About this chart: ', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                        TextSpan(text: widget.report.aboutChart),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPieAndContributors(
    Map<String, double> contributors,
    double total,
    List<Color> colors,
  ) {
    final entries = contributors.entries.toList();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        spacing: 20,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(130, 130),
                  painter: _ReportPieChartPainter(
                    values: entries.map((e) => e.value).toList(),
                    colors: colors,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('CONTRIBUTORS', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                    Text('${entries.length}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  ],
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 18,
            runSpacing: 10,
            children: List.generate(entries.length, (i) {
              final e = entries[i];
              final pct = total > 0 ? (e.value / total) * 100 : 0.0;
              final dotColor = colors[i % colors.length];
              return SizedBox(
                width: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                          Text('${pct.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                          Text('(${formatReportInr(e.value)})', style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _chartTypeBtn(String label, IconData icon, ReportChartType type) {
    final active = _chartType == type;
    return InkWell(
      onTap: () => setState(() => _chartType = type),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: active ? _magenta : const Color(0xFF64748B)),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: active ? _magenta : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableCard(List<ReportRowData> rows) {
    final cols = widget.report.columns;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                Expanded(flex: 3, child: Text(cols[0], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
                Expanded(flex: 3, child: Text(cols[1], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
                Expanded(flex: 3, child: Text(cols[2], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(cols[3], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B))),
                  ),
                ),
              ],
            ),
          ),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Text('No records match the selected date range.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (_, i) {
                final r = rows[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(r.col1, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(r.col2, style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155))),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(_formatIsoDate(r.date), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                      ),
                      Expanded(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            formatReportInr(r.amount),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _magenta),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ReportBarChartPainter extends CustomPainter {
  final List<double> values;
  final Color accent;
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  _ReportBarChartPainter({required this.values, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = values.fold<double>(0.0, math.max);
    final safeMax = maxVal <= 0 ? 1.0 : maxVal;
    const leftPad = 42.0;
    const bottomPad = 24.0;
    const topPad = 10.0;
    final chartW = size.width - leftPad - 8;
    final chartH = size.height - bottomPad - topPad;

    final gridPaint = Paint()..color = const Color(0xFFE2E8F0)..strokeWidth = 1;
    final barPaint = Paint()..color = accent..style = PaintingStyle.fill;

    for (int g = 0; g <= 3; g++) {
      final y = topPad + chartH * (1 - g / 3);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - 8, y), gridPaint);
      final labelVal = (safeMax * g / 3).round();
      final tp = TextPainter(
        text: TextSpan(text: '₹$labelVal', style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 40);
      tp.paint(canvas, Offset(0, y - 6));
    }

    final slotW = chartW / 12;
    final barW = math.min(22.0, slotW * 0.56);
    for (int i = 0; i < 12; i++) {
      final cx = leftPad + slotW * i + slotW / 2;
      final h = (values[i] / safeMax) * chartH;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW / 2, topPad + chartH - math.max(h, 2), barW, math.max(h, 2)),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(rect, barPaint);

      final mp = TextPainter(
        text: TextSpan(text: _months[i], style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B))),
        textDirection: TextDirection.ltr,
      )..layout();
      mp.paint(canvas, Offset(cx - mp.width / 2, topPad + chartH + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _ReportBarChartPainter oldDelegate) => oldDelegate.values != values;
}

class _ReportLineChartPainter extends CustomPainter {
  final List<double> values;
  final Color accent;
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  _ReportLineChartPainter({required this.values, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = values.fold<double>(0.0, math.max);
    final safeMax = maxVal <= 0 ? 1.0 : maxVal;
    const leftPad = 42.0;
    const bottomPad = 24.0;
    const topPad = 10.0;
    final chartW = size.width - leftPad - 12;
    final chartH = size.height - bottomPad - topPad;

    final gridPaint = Paint()..color = const Color(0xFFE2E8F0)..strokeWidth = 1;
    for (int g = 0; g <= 3; g++) {
      final y = topPad + chartH * (1 - g / 3);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - 8, y), gridPaint);
      final labelVal = (safeMax * g / 3).round();
      final tp = TextPainter(
        text: TextSpan(text: '₹$labelVal', style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 40);
      tp.paint(canvas, Offset(0, y - 6));
    }

    final points = <Offset>[];
    final step = chartW / 11;
    for (int i = 0; i < 12; i++) {
      final x = leftPad + step * i;
      final y = topPad + chartH - (values[i] / safeMax) * chartH;
      points.add(Offset(x, y));

      final mp = TextPainter(
        text: TextSpan(text: _months[i], style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B))),
        textDirection: TextDirection.ltr,
      )..layout();
      mp.paint(canvas, Offset(x - mp.width / 2, topPad + chartH + 6));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    final fillPath = Path()
      ..moveTo(points.first.dx, topPad + chartH)
      ..lineTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
      fillPath.lineTo(points[i].dx, points[i].dy);
    }
    fillPath.lineTo(points.last.dx, topPad + chartH);
    fillPath.close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [accent.withValues(alpha: 0.25), accent.withValues(alpha: 0.02)],
        ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH)),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = accent
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke,
    );

    final dotFill = Paint()..color = Colors.white;
    final dotStroke = Paint()..color = accent..strokeWidth = 2..style = PaintingStyle.stroke;
    for (final pt in points) {
      canvas.drawCircle(pt, 3.5, dotFill);
      canvas.drawCircle(pt, 3.5, dotStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _ReportLineChartPainter oldDelegate) => oldDelegate.values != values;
}

class _ReportPieChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _ReportPieChartPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0.0, (s, v) => s + v);
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (total <= 0) {
      canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        Paint()..color = const Color(0xFFE2E8F0)..strokeWidth = 18..style = PaintingStyle.stroke,
      );
      return;
    }

    double startAngle = -math.pi / 2;
    for (int i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = colors[i % colors.length]
          ..strokeWidth = 18
          ..style = PaintingStyle.stroke,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _ReportPieChartPainter oldDelegate) => oldDelegate.values != values;
}
