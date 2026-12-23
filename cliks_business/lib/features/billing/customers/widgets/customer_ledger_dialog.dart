import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../models/customer_models.dart';
import '../providers/customers_state_provider.dart';

class CustomerLedgerDialog extends ConsumerStatefulWidget {
  final CustomerModel customer;
  final VoidCallback onOpenMonthlyBill;
  final VoidCallback onOpenRecordPayment;

  const CustomerLedgerDialog({
    super.key,
    required this.customer,
    required this.onOpenMonthlyBill,
    required this.onOpenRecordPayment,
  });

  @override
  ConsumerState<CustomerLedgerDialog> createState() =>
      _CustomerLedgerDialogState();
}

class _CustomerLedgerDialogState extends ConsumerState<CustomerLedgerDialog> {
  DateTime? _fromDate;
  DateTime? _toDate;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadLedger);
  }

  Future<void> _loadLedger() async {
    await ref.read(customersStateProvider.notifier).loadCustomerLedger(
          widget.customer.id,
          fromDate: _fromDate != null ? formatIsoDate(_fromDate!) : null,
          toDate: _toDate != null ? formatIsoDate(_toDate!) : null,
        );
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = (isFrom ? _fromDate : _toDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
      await _loadLedger();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customersStateProvider);
    final c = state.customers.firstWhere(
      (item) => item.id == widget.customer.id,
      orElse: () => widget.customer,
    );
    final ledger = state.ledgersByCustomer[c.id];
    final isLoading = state.loadingLedgerIds.contains(c.id);
    final error = state.ledgerErrors[c.id];
    final isSmall = MediaQuery.of(context).size.width < 600;

    final openingBal = (ledger != null && ledger.openingBalance != 0)
        ? ledger.openingBalance
        : c.openingBalance;
    final totalDebit = ledger?.totalDebit ?? c.totalInvoiced;
    final entries = ledger?.entries ?? const <CustomerLedgerEntryModel>[];
    final netOutstanding = ledger != null
        ? (ledger.netOutstanding != 0 || entries.isNotEmpty
            ? ledger.netOutstanding
            : (openingBal + totalDebit - ledger.totalCredit))
        : c.outstanding;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isSmall ? 12 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isSmall ? 14 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: c.avatarBg,
                        child: Text(
                          c.avatarLetter,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: c.avatarFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Statement of Account — ${c.businessName}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onOpenMonthlyBill();
                        },
                        icon: const Icon(
                          LucideIcons.calendar,
                          size: 13,
                          color: Color(0xFF15803D),
                        ),
                        label: const Text(
                          'Monthly Bill',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF15803D),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFECFDF5),
                          side: const BorderSide(color: Color(0xFFA7F3D0)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onOpenRecordPayment();
                        },
                        icon: const Icon(
                          LucideIcons.wallet,
                          size: 13,
                          color: Color(0xFF5B21B6),
                        ),
                        label: const Text(
                          'Record Payment',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF5B21B6),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFF5F3FF),
                          side: const BorderSide(color: Color(0xFFDDD6FE)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          AppSnackbar.show(
                            context,
                            'Statement ready for ${c.name} (${entries.length} entries).',
                            type: SnackType.success,
                          );
                        },
                        icon: const Icon(
                          LucideIcons.printer,
                          size: 13,
                          color: Color(0xFF334155),
                        ),
                        label: const Text(
                          'Print / Export PDF',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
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
                ],
              ),
              const SizedBox(height: 12),

              // Date Range Filter Bar
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickDate(isFrom: true),
                    icon: const Icon(LucideIcons.calendar, size: 13),
                    label: Text(
                      _fromDate != null
                          ? 'From: ${formatDisplayDate(_fromDate)}'
                          : 'From Date',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickDate(isFrom: false),
                    icon: const Icon(LucideIcons.calendar, size: 13),
                    label: Text(
                      _toDate != null
                          ? 'To: ${formatDisplayDate(_toDate)}'
                          : 'To Date',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  if (_fromDate != null || _toDate != null)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _fromDate = null;
                          _toDate = null;
                        });
                        _loadLedger();
                      },
                      child: const Text(
                        'Clear Dates',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Refresh Ledger',
                    onPressed: _loadLedger,
                    icon: const Icon(
                      LucideIcons.refreshCw,
                      size: 15,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3 Summary KPIs
              LayoutBuilder(
                builder: (context, kpiConstraints) {
                  final stackKpis = kpiConstraints.maxWidth < 460;
                  final kpis = [
                    _summaryBox(
                      'OPENING BALANCE',
                      formatInr(openingBal),
                      const Color(0xFFF8FAFC),
                      const Color(0xFF0F172A),
                    ),
                    _summaryBox(
                      'TOTAL CREDIT GIVEN',
                      formatInr(totalDebit),
                      const Color(0xFFF8FAFC),
                      const Color(0xFF0F172A),
                    ),
                    _summaryBox(
                      'NET OUTSTANDING',
                      formatInr(netOutstanding),
                      const Color(0xFFECFDF5),
                      const Color(0xFF15803D),
                    ),
                  ];
                  if (stackKpis) {
                    return Column(
                      children: [
                        for (int i = 0; i < kpis.length; i++) ...[
                          kpis[i],
                          if (i < kpis.length - 1) const SizedBox(height: 8),
                        ],
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: kpis[0]),
                      const SizedBox(width: 12),
                      Expanded(child: kpis[1]),
                      const SizedBox(width: 12),
                      Expanded(child: kpis[2]),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              if (isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (error != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.alertCircle,
                        size: 16,
                        color: Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          error,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _loadLedger,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else
                _buildEntriesSection(entries, isSmall),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEntriesSection(
    List<CustomerLedgerEntryModel> entries,
    bool isSmall,
  ) {
    if (isSmall) {
      if (entries.isEmpty) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Text(
              'No ledger transactions recorded yet.',
              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            ),
          ),
        );
      }

      return Column(
        children: entries.map((e) {
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatDisplayDate(e.date),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: e.credit > 0
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFDBEAFE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        e.type,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: e.credit > 0
                              ? const Color(0xFF15803D)
                              : const Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  e.reference.isNotEmpty
                      ? '${e.reference}${e.description.isNotEmpty ? ' • ${e.description}' : ''}'
                      : (e.description.isNotEmpty ? e.description : 'Ledger Entry'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      e.debit > 0
                          ? 'Debit: ${formatInr(e.debit)}'
                          : 'Credit: ${formatInr(e.credit)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: e.debit > 0
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF15803D),
                      ),
                    ),
                    Text(
                      'Bal: ${formatInr(e.runningBalance)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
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
                    'TRANSACTION TYPE',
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
                    'DETAILS / REFERENCE',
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
                    'DEBIT (INVOICE)',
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
                    'CREDIT (PAYMENT)',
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
                    'RUNNING BALANCE',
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
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 34, horizontal: 16),
              child: Text(
                'No ledger transactions recorded yet.',
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            )
          else
            for (final e in entries)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        formatDisplayDate(e.date),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        e.type,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        e.reference.isNotEmpty
                            ? '${e.reference}${e.description.isNotEmpty ? ' • ${e.description}' : ''}'
                            : (e.description.isNotEmpty ? e.description : '—'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF475569),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        e.debit > 0 ? formatInr(e.debit) : '—',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: e.debit > 0
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        e.credit > 0 ? formatInr(e.credit) : '—',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: e.credit > 0
                              ? const Color(0xFF15803D)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        formatInr(e.runningBalance),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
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

  Widget _summaryBox(String label, String value, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
