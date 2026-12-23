import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../reports/models/reports_models.dart';
import '../reports/providers/reports_state_provider.dart';
import '../reports/services/reports_api_service.dart';

class ReportViewerDialog extends ConsumerStatefulWidget {
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;

  const ReportViewerDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
  });

  @override
  ConsumerState<ReportViewerDialog> createState() => _ReportViewerDialogState();
}

class _ReportViewerDialogState extends ConsumerState<ReportViewerDialog> {
  static const Color _magenta = Color(0xFFD61F69);
  static const Color _magentaSoft = Color(0xFFFDF2F8);

  late DateTime _fromDate;
  late DateTime _toDate;
  ReportVizView _vizView = ReportVizView.dualSplit;
  ReportChartType _chartType = ReportChartType.bar;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  bool _isLoading = true;
  String? _error;
  ReportDataset? _dataset;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month, 1);
    _toDate = DateTime(now.year, now.month, now.day);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadReport());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReport({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final ds = await ref.read(reportsStateProvider.notifier).fetchReportDataset(
            title: widget.title,
            subtitle: widget.subtitle,
            category: widget.category,
            icon: widget.icon,
            fromDate: _fromDate,
            toDate: _toDate,
            forceRefresh: forceRefresh,
          );
      if (!mounted) return;
      setState(() {
        _dataset = ds;
        _chartType = ds.defaultChartType;
        _isLoading = false;
      });
    } on ReportsApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load this report. Please try again.';
        _isLoading = false;
      });
    }
  }

  List<ReportRowData> get _filteredRows {
    final all = _dataset?.rows ?? const [];
    if (_searchQuery.isEmpty) return all;
    return all.where((r) {
      return r.col1.toLowerCase().contains(_searchQuery) ||
          r.col2.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  List<double> _monthlySeries(List<ReportRowData> rows) {
    final buckets = List<double>.filled(12, 0.0);
    for (final r in rows) {
      final amt = r.amount;
      if (amt == null || !amt.isFinite) continue;
      final m = (r.date?.month ?? _toDate.month) - 1;
      if (m >= 0 && m < 12) buckets[m] += amt;
    }
    return buckets;
  }

  Map<String, double> _contributorBreakdown(List<ReportRowData> rows) {
    final map = <String, double>{};
    for (final r in rows) {
      final amt = r.amount;
      if (amt == null || !amt.isFinite) continue;
      final key = r.col2.isNotEmpty && r.col2 != 'Customer Revenue'
          ? r.col2
          : r.col1;
      map[key] = (map[key] ?? 0) + amt;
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

  String _csvEscape(String value) {
    final clean = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  void _exportCsv(List<ReportRowData> rows) {
    final ds = _dataset;
    if (ds == null || rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No report data available to export.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final fromIso = _formatIsoDate(_fromDate);
    final toIso = _formatIsoDate(_toDate);
    final safeName = widget.title
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final fileName = '$safeName-$fromIso-to-$toIso.csv';

    final buf = StringBuffer()
      ..writeln('# ${widget.title} ($fromIso to $toIso)')
      ..writeln(ds.columns.map(_csvEscape).join(','));
    for (final r in rows) {
      final dateStr =
          r.date != null ? _formatIsoDate(r.date!) : '$fromIso..$toIso';
      final amtStr = r.amount != null ? r.amount!.toStringAsFixed(2) : '—';
      buf.writeln([
        _csvEscape(r.col1),
        _csvEscape(r.col2),
        _csvEscape(dateStr),
        _csvEscape(amtStr),
      ].join(','));
    }
    final total = rows.fold<double>(
      0.0,
      (s, r) => s + ((r.amount != null && r.amount!.isFinite) ? r.amount! : 0.0),
    );
    buf.writeln('TOTAL,,,${total.toStringAsFixed(2)}');

    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$fileName (${rows.length} rows) copied as CSV.'),
        backgroundColor: _magenta,
        behavior: SnackBarBehavior.floating,
        width: 420,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filteredRows;
    final total = rows.fold<double>(
      0.0,
      (s, r) => s + ((r.amount != null && r.amount!.isFinite) ? r.amount! : 0.0),
    );
    final monthly = _monthlySeries(rows);
    final contributors = _contributorBreakdown(rows);
    final ds = _dataset;

    final isMobileScreen = MediaQuery.sizeOf(context).width < 680;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobileScreen ? 10 : 20,
        vertical: isMobileScreen ? 14 : 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 1020,
          maxHeight: MediaQuery.of(context).size.height * (isMobileScreen ? 0.92 : 0.9),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final isWide = box.maxWidth >= 780;
            final isMobile = box.maxWidth < 600;
            final boundingRangeWidget = _buildBoundingRangeBar(isMobile);
            final vizViewWidget = _buildVizViewBar(isMobile);

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isMobile ? 16 : 22,
                    isMobile ? 14 : 18,
                    isMobile ? 14 : 18,
                    isMobile ? 8 : 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: TextStyle(
                                fontSize: isMobile ? 16 : 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.subtitle,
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

                if (!isMobile) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: boundingRangeWidget,
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: vizViewWidget,
                  ),
                  const SizedBox(height: 12),
                ],

                // Body
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 14 : 22,
                      vertical: isMobile ? 4 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isMobile) ...[
                          boundingRangeWidget,
                          const SizedBox(height: 8),
                          vizViewWidget,
                          const SizedBox(height: 10),
                        ],
                        if (_isLoading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(color: _magenta),
                                  SizedBox(height: 12),
                                  Text(
                                    'Loading report data...',
                                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (_error != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(LucideIcons.circleAlert, size: 28, color: Color(0xFFDC2626)),
                                const SizedBox(height: 10),
                                const Text(
                                  'Unable to load this report. Please try again.',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF991B1B)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: () => _loadReport(forceRefresh: true),
                                  style: ElevatedButton.styleFrom(backgroundColor: _magenta, foregroundColor: Colors.white),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        else if (ds != null && !ds.isSupported)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: Text(
                              ds.unavailableReason ?? 'This report is not supported by the current backend API.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                            ),
                          )
                        else
                          Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      if (ds != null && ds.summaryMetrics.isNotEmpty) ...[
                                        Wrap(
                                          spacing: 10,
                                          runSpacing: 8,
                                          children: ds.summaryMetrics.entries
                                              .map(
                                                (e) => Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFF8FAFC),
                                                    borderRadius: BorderRadius.circular(10),
                                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(e.key, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                                                      const SizedBox(height: 2),
                                                      Text(e.value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                                    ],
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                      if (ds?.unavailableReason != null) ...[
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          margin: const EdgeInsets.only(bottom: 10),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFFBEB),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: const Color(0xFFFDE68A)),
                                          ),
                                          child: Text(
                                            ds!.unavailableReason!,
                                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
                                          ),
                                        ),
                                      ],
                                      if (_vizView == ReportVizView.tabular)
                                        _buildTableCard(rows)
                                      else if (_vizView == ReportVizView.graph)
                                        _buildChartCard(total, monthly, contributors, rows.length)
                                      else if (isWide)
                                        Row(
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
                                      else
                                        Column(
                                          children: [
                                            _buildChartCard(total, monthly, contributors, rows.length),
                                            const SizedBox(height: 14),
                                            _buildTableCard(rows),
                                          ],
                                        ),
                                    ],
                                  ),
                      ],
                    ),
                  ),
                ),

                // Footer
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(
                    isMobile ? 14 : 22,
                    10,
                    isMobile ? 14 : 22,
                    isMobile ? 12 : 16,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: isMobile
                      ? Row(
                          children: [
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF334155),
                                side: const BorderSide(color: Color(0xFFE2E8F0)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Close', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: (_isLoading || rows.isEmpty) ? null : () => _exportCsv(rows),
                                icon: const Icon(LucideIcons.download, size: 14),
                                label: const Text(
                                  'Export CSV',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _magenta,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 8,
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
                            ElevatedButton.icon(
                              onPressed: (_isLoading || rows.isEmpty) ? null : () => _exportCsv(rows),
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

  Widget _buildBoundingRangeBar(bool isMobile) {
    if (isMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _datePickerChip(_fromDate, (picked) {
                if (picked == null) return;
                if (picked.isAfter(_toDate)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('From Date cannot be after To Date.')),
                  );
                  return;
                }
                setState(() => _fromDate = picked);
                _loadReport();
              }),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text('→', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF94A3B8))),
            ),
            Expanded(
              child: _datePickerChip(_toDate, (picked) {
                if (picked == null) return;
                if (picked.isBefore(_fromDate)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('To Date cannot be before From Date.')),
                  );
                  return;
                }
                setState(() => _toDate = picked);
                _loadReport();
              }),
            ),
            const SizedBox(width: 6),
            InkWell(
              onTap: _isLoading ? null : () => _loadReport(forceRefresh: true),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Icon(LucideIcons.refreshCw, size: 14, color: Color(0xFF334155)),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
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
          _datePickerChip(_fromDate, (picked) {
            if (picked == null) return;
            if (picked.isAfter(_toDate)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('From Date cannot be after To Date.')),
              );
              return;
            }
            setState(() => _fromDate = picked);
            _loadReport();
          }),
          const Text('TO', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8))),
          _datePickerChip(_toDate, (picked) {
            if (picked == null) return;
            if (picked.isBefore(_fromDate)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('To Date cannot be before From Date.')),
              );
              return;
            }
            setState(() => _toDate = picked);
            _loadReport();
          }),
          OutlinedButton.icon(
            onPressed: _isLoading ? null : () => _loadReport(forceRefresh: true),
            icon: const Icon(LucideIcons.refreshCw, size: 12),
            label: const Text('Refresh', style: TextStyle(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildVizViewBar(bool isMobile) {
    if (isMobile) {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(child: _vizChip('Table', LucideIcons.table2, ReportVizView.tabular)),
            const SizedBox(width: 4),
            Expanded(child: _vizChip('Graph', LucideIcons.barChart2, ReportVizView.graph)),
            const SizedBox(width: 4),
            Expanded(child: _vizChip('Split', LucideIcons.columns2, ReportVizView.dualSplit)),
          ],
        ),
      );
    }

    return Container(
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _formatDateLabel(dt),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                ),
              ),
            ),
            const SizedBox(width: 6),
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
                child: Icon(widget.icon, size: 15, color: _magenta),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.title} Performance Trends',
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
                        TextSpan(text: _dataset?.aboutChart ?? ''),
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
    final cols = _dataset?.columns ?? const ['ITEM', 'DETAILS', 'DATE', 'AMOUNT'];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                hintText: 'Filter table rows...',
                prefixIcon: const Icon(LucideIcons.search, size: 14, color: Color(0xFF94A3B8)),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(
                top: BorderSide(color: Color(0xFFE2E8F0)),
                bottom: BorderSide(color: Color(0xFFE2E8F0)),
              ),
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
              child: Text(
                'No report data available for the selected period.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (_, i) {
                final r = rows[i];
                final col3 = r.date != null
                    ? _formatIsoDate(r.date!)
                    : (r.col3Text ?? '${_formatIsoDate(_fromDate)}..${_formatIsoDate(_toDate)}');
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
                        child: Text(col3, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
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
