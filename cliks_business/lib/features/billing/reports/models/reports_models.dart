import 'package:flutter/material.dart';

enum ReportVizView { tabular, graph, dualSplit }

enum ReportChartType { bar, line, pie }

double? safeReportDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value.isFinite ? value : null;
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }
  final parsed = double.tryParse(value.toString().replaceAll(',', '').trim());
  return (parsed != null && parsed.isFinite) ? parsed : null;
}

int? safeReportInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.isFinite ? value.toInt() : null;
  return int.tryParse(value.toString().replaceAll(',', '').trim());
}

DateTime? safeReportDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  final s = value.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

/// Formats numbers in Indian numbering system (`₹1,12,943`) without scientific notation.
String formatReportInr(double? value, {bool compact = false}) {
  if (value == null || !value.isFinite) return '—';
  final neg = value < 0;
  final abs = value.abs();
  if (compact) {
    if (abs >= 10000000) {
      final cr = abs / 10000000;
      return '${neg ? '-' : ''}₹${cr.toStringAsFixed(cr >= 100 ? 0 : 1)}Cr';
    }
    if (abs >= 100000) {
      final l = abs / 100000;
      return '${neg ? '-' : ''}₹${l.toStringAsFixed(l >= 100 ? 0 : 1)}L';
    }
    if (abs >= 1000) {
      final k = abs / 1000;
      return '${neg ? '-' : ''}₹${k.toStringAsFixed(k >= 100 ? 0 : 1)}K';
    }
  }

  // Avoid scientific notation for very large finite numbers by rounding to integer string
  final whole = abs >= 1e15
      ? abs.toStringAsFixed(0)
      : abs.round().toString();
  var formatted = whole;
  if (whole.length > 3 && !whole.contains('e') && !whole.contains('E')) {
    final last3 = whole.substring(whole.length - 3);
    final rest = whole.substring(0, whole.length - 3);
    final buf = StringBuffer();
    for (int i = 0; i < rest.length; i++) {
      buf.write(rest[i]);
      final rem = rest.length - 1 - i;
      if (rem > 0 && rem % 2 == 0) buf.write(',');
    }
    formatted = '${buf.toString()},$last3';
  }
  return '${neg ? '-' : ''}₹$formatted';
}

class DashboardPeriodBreakdown {
  final double sales;
  final double purchases;
  final double expenses;
  final double netProfit;
  final String label;

  const DashboardPeriodBreakdown({
    this.sales = 0,
    this.purchases = 0,
    this.expenses = 0,
    this.netProfit = 0,
    this.label = '',
  });

  factory DashboardPeriodBreakdown.fromJson(Map<String, dynamic> json) {
    final s = safeReportDouble(json['sales']) ?? 0.0;
    final p = safeReportDouble(json['purchases']) ?? 0.0;
    final e = safeReportDouble(json['expenses']) ?? 0.0;
    final np = safeReportDouble(json['net_profit'] ?? json['netProfit']) ??
        (s - p - e);
    return DashboardPeriodBreakdown(
      sales: s,
      purchases: p,
      expenses: e,
      netProfit: np,
      label: (json['label'] ?? '').toString(),
    );
  }
}

class ReportsDashboardSummary {
  final double? totalSales;
  final double? totalPurchases;
  final double? totalExpenses;
  final double? netProfit;
  final String? activePeriod;
  final String? periodLabel;
  final String? fyLabel;
  final Map<String, DashboardPeriodBreakdown> breakdown;
  final List<double> monthlySales;
  final bool hasData;

  const ReportsDashboardSummary({
    this.totalSales,
    this.totalPurchases,
    this.totalExpenses,
    this.netProfit,
    this.activePeriod,
    this.periodLabel,
    this.fyLabel,
    this.breakdown = const {},
    this.monthlySales = const [],
    this.hasData = false,
  });

  factory ReportsDashboardSummary.fromJson(Map<String, dynamic> json) {
    final rawBreakdown = json['breakdown'];
    final parsedBreakdown = <String, DashboardPeriodBreakdown>{};
    if (rawBreakdown is Map) {
      rawBreakdown.forEach((k, v) {
        if (v is Map) {
          parsedBreakdown[k.toString()] = DashboardPeriodBreakdown.fromJson(
            Map<String, dynamic>.from(v),
          );
        }
      });
    }

    final rawMonthly = json['monthly_sales'] ?? json['monthlySales'];
    final parsedMonthly = <double>[];
    if (rawMonthly is List) {
      for (final item in rawMonthly) {
        parsedMonthly.add(safeReportDouble(item) ?? 0.0);
      }
    }

    return ReportsDashboardSummary(
      totalSales: safeReportDouble(
        json['total_sales'] ?? json['totalSales'] ?? json['sales'],
      ),
      totalPurchases: safeReportDouble(
        json['total_purchases'] ?? json['totalPurchases'] ?? json['purchases'],
      ),
      totalExpenses: safeReportDouble(
        json['total_expenses'] ?? json['totalExpenses'] ?? json['expenses'],
      ),
      netProfit: safeReportDouble(json['net_profit'] ?? json['netProfit']),
      activePeriod: (json['active_period'] ?? json['activePeriod'])?.toString(),
      periodLabel: (json['period_label'] ?? json['periodLabel'])?.toString(),
      fyLabel: (json['fy_label'] ?? json['fyLabel'])?.toString(),
      breakdown: parsedBreakdown,
      monthlySales: parsedMonthly,
      hasData: json.isNotEmpty,
    );
  }
}

class ReportRowData {
  final String col1;
  final String col2;
  final DateTime? date;
  final double? amount;
  final String? col3Text;
  final String? col4Text;

  const ReportRowData({
    required this.col1,
    required this.col2,
    this.date,
    this.amount,
    this.col3Text,
    this.col4Text,
  });
}

class ReportDataset {
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;
  final List<String> columns;
  final String aboutChart;
  final List<ReportRowData> rows;
  final Map<String, String> summaryMetrics;
  final bool isSupported;
  final String? unavailableReason;
  final ReportChartType defaultChartType;

  const ReportDataset({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.columns,
    required this.aboutChart,
    required this.rows,
    this.summaryMetrics = const {},
    this.isSupported = true,
    this.unavailableReason,
    this.defaultChartType = ReportChartType.bar,
  });

  double get totalAmount => rows.fold<double>(
        0.0,
        (sum, r) => sum + ((r.amount != null && r.amount!.isFinite) ? r.amount! : 0.0),
      );
}
