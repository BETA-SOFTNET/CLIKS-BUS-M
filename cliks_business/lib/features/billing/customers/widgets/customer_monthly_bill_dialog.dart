import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../models/customer_models.dart';
import '../providers/customers_state_provider.dart';

class CustomerMonthlyBillDialog extends ConsumerStatefulWidget {
  final CustomerModel customer;

  const CustomerMonthlyBillDialog({super.key, required this.customer});

  @override
  ConsumerState<CustomerMonthlyBillDialog> createState() =>
      _CustomerMonthlyBillDialogState();
}

class _CustomerMonthlyBillDialogState
    extends ConsumerState<CustomerMonthlyBillDialog> {
  late String _selectedMonthKey;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonthKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  static String _monthLabel(String ymKey) {
    final parts = ymKey.split('-');
    if (parts.length != 2) return ymKey;
    final y = int.tryParse(parts[0]) ?? 2026;
    final m = int.tryParse(parts[1]) ?? 1;
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final name = (m >= 1 && m <= 12) ? names[m - 1] : 'Month $m';
    return '$name $y';
  }

  List<String> _buildAvailableMonths(
    List<CustomerInvoiceSummaryModel> customerInvoices,
  ) {
    final keys = <String>{};
    final now = DateTime.now();
    for (var i = 0; i < 6; i++) {
      final dt = DateTime(now.year, now.month - i, 1);
      keys.add('${dt.year}-${dt.month.toString().padLeft(2, '0')}');
    }
    for (final inv in customerInvoices) {
      final dt = inv.date;
      if (dt != null) {
        keys.add('${dt.year}-${dt.month.toString().padLeft(2, '0')}');
      }
    }
    final sorted = keys.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customersStateProvider);
    final customerInvoices = state.invoicesForCustomer(widget.customer);
    final months = _buildAvailableMonths(customerInvoices);
    if (!months.contains(_selectedMonthKey) && months.isNotEmpty) {
      _selectedMonthKey = months.first;
    }

    final monthlyInvoices = customerInvoices.where((inv) {
      final dt = inv.date;
      if (dt == null) return false;
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      return key == _selectedMonthKey;
    }).toList();

    final monthlyTotal = monthlyInvoices.fold<double>(
      0.0,
      (s, e) => s + e.totalAmount,
    );
    final paidInMonth = monthlyInvoices.fold<double>(
      0.0,
      (s, e) => s + e.paidAmount,
    );
    final balanceDue = monthlyInvoices.fold<double>(
      0.0,
      (s, e) => s + e.dueAmount,
    );

    final isSmall = MediaQuery.of(context).size.width < 600;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isSmall ? 12 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isSmall ? 14 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.receipt,
                      size: 18,
                      color: Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Monthly Consolidated Bill — ${widget.customer.name}',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Select a month to combine all customer deliveries / invoices into one consolidated statement.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: Color(0xFF64748B),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 195,
                    child: DropdownButtonFormField<String>(
                      value: _selectedMonthKey,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                      ),
                      items: months
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                _monthLabel(m),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedMonthKey = v);
                      },
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      AppSnackbar.show(
                        context,
                        'Prepared Monthly Consolidated Bill (${_monthLabel(_selectedMonthKey)}) for ${widget.customer.name}.',
                        type: SnackType.success,
                      );
                    },
                    icon: const Icon(LucideIcons.printer, size: 14),
                    label: const Text(
                      'Print Monthly Bill',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (state.isLoadingReports)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth < 480 ? 2 : 4;
                    const sp = 10.0;
                    final w = (c.maxWidth - sp * (cols - 1)) / cols;
                    return Wrap(
                      spacing: sp,
                      runSpacing: sp,
                      children: [
                        _kpiTile(
                          w,
                          'Deliveries / Bills',
                          '${monthlyInvoices.length}',
                          const Color(0xFFF8FAFC),
                          const Color(0xFF0F172A),
                        ),
                        _kpiTile(
                          w,
                          'Monthly Total',
                          formatInr(monthlyTotal),
                          const Color(0xFFEFF6FF),
                          const Color(0xFF1D4ED8),
                        ),
                        _kpiTile(
                          w,
                          'Paid in Month',
                          formatInr(paidInMonth),
                          const Color(0xFFECFDF5),
                          const Color(0xFF15803D),
                        ),
                        _kpiTile(
                          w,
                          'Balance Due',
                          formatInr(balanceDue),
                          const Color(0xFFFEF2F2),
                          const Color(0xFFDC2626),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'Item-wise Monthly Summary',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      if (!isSmall)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(12),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'DATE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'INVOICE NUMBER',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'ITEMS',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'TOTAL',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'PAID',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'DUE',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (monthlyInvoices.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 34,
                            horizontal: 16,
                          ),
                          child: Text(
                            'No invoices found for ${_monthLabel(_selectedMonthKey)}.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        )
                      else
                        for (final inv in monthlyInvoices)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: Color(0xFFF1F5F9)),
                              ),
                            ),
                            child: isSmall
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            inv.invoiceNumber,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            formatDisplayDate(inv.date),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        inv.itemsSummary,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Total: ${formatInr(inv.totalAmount)}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            'Due: ${formatInr(inv.dueAmount)}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: inv.dueAmount > 0
                                                  ? const Color(0xFFDC2626)
                                                  : const Color(0xFF15803D),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  )
                                : Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          formatDisplayDate(inv.date),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          inv.invoiceNumber,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Text(
                                          inv.itemsSummary,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          formatInr(inv.totalAmount),
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          formatInr(inv.paidAmount),
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Color(0xFF15803D),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          formatInr(inv.dueAmount),
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: inv.dueAmount > 0
                                                ? const Color(0xFFDC2626)
                                                : const Color(0xFF64748B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpiTile(
    double width,
    String label,
    String value,
    Color bg,
    Color fg,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: fg.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
