import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../data/models/payment_transaction_models.dart';
import '../providers/payments_refresh_coordinator.dart';

class BankReconciliationWorkspaceDialog extends ConsumerStatefulWidget {
  const BankReconciliationWorkspaceDialog({super.key});

  @override
  ConsumerState<BankReconciliationWorkspaceDialog> createState() =>
      _BankReconciliationWorkspaceDialogState();
}

class _BankReconciliationWorkspaceDialogState
    extends ConsumerState<BankReconciliationWorkspaceDialog> {
  int _activeTab = 0; // 0: Overall, 1: Platform History, 2: Bank Statement
  String _selectedBankId = 'cash_register';
  String _statementPeriod = 'All Dates';
  String _platformPeriod = 'All Dates';
  String? _uploadedFileName;
  final Set<String> _matchedIds = {};
  final Set<String> _rejectedIds = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(paymentsRefreshCoordinatorProvider.notifier)
          .loadModule(PaymentsModule.transactions);
    });
  }

  Future<void> _pickStatementFile() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'xlsx', 'xls', 'pdf'],
    );
    if (res != null && res.files.isNotEmpty && mounted) {
      setState(() => _uploadedFileName = res.files.single.name);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Loaded statement "${res.files.single.name}".'),
          backgroundColor: const Color(0xFF166534),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final coordState = ref.watch(paymentsRefreshCoordinatorProvider);
    final txData = coordState.transactionsData;
    final accounts = txData?.combinedAccounts ?? txData?.bankAccounts ?? const <CashFlowAccount>[];
    final txs = txData?.transactions ?? const <CashFlowTransaction>[];

    final bankOptions = <({String id, String label, double balance})>[
      ...accounts.map(
        (a) => (
          id: a.id.toString(),
          label: a.displayName,
          balance: a.balance,
        ),
      ),
    ];

    final selectedBank = bankOptions.isEmpty
        ? (id: '', label: 'No Account Available', balance: 0.0)
        : bankOptions.firstWhere(
            (b) => b.id == _selectedBankId,
            orElse: () => bankOptions.first,
          );

    final selectedBankObj = accounts.isEmpty
        ? null
        : accounts.firstWhere(
            (a) => a.id.toString() == selectedBank.id,
            orElse: () => accounts.first,
          );

    // Account-isolated transactions
    final accountTxs = txs.where((t) {
      if (selectedBankObj == null) return true;
      if (t.accountId != null) {
        return t.accountId.toString() == selectedBankObj.id.toString();
      }
      final mode = (t.schedule ?? '').toLowerCase();
      if (mode.isNotEmpty) {
        return selectedBankObj.isCash
            ? mode.contains('cash')
            : !mode.contains('cash');
      }
      return true;
    }).toList();

    // Period filter for platform transactions
    final now = DateTime.now();
    final filteredPlatformTxs = accountTxs.where((t) {
      if (_platformPeriod == 'All Dates') return true;
      final d = t.date ?? t.createdAt;
      if (d == null) return false;
      if (_platformPeriod == 'This Month') {
        return d.year == now.year && d.month == now.month;
      }
      if (_platformPeriod == 'Last 30 Days') {
        return now.difference(d).inDays <= 30;
      }
      return true;
    }).toList();

    final pendingTxs = filteredPlatformTxs
        .where(
          (t) =>
              !_matchedIds.contains(t.id.toString()) &&
              !_rejectedIds.contains(t.id.toString()),
        )
        .toList();

    final isMobile = MediaQuery.sizeOf(context).width < 680;
    final maxWidth = isMobile ? double.infinity : 960.0;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 28,
        vertical: isMobile ? 16 : 28,
      ),
      child: Center(
        child: Container(
          width: maxWidth,
          constraints: BoxConstraints(
            maxWidth: 980,
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            children: [
              // Dark Forest Green Header
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 14 : 22,
                  vertical: isMobile ? 14 : 16,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFF0E4429),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final titleRow = Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            LucideIcons.landmark,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Bank Statement Reconciliation Workspace',
                                    style: TextStyle(
                                      fontSize: isMobile ? 14 : 16,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0EA5E9),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'Multi-Bank',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Account-isolated statement parsing, platform transaction matching & reconciliation ledger',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );

                    final rightControls = Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          height: 34,
                          constraints: BoxConstraints(maxWidth: isMobile ? 165 : 240),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selectedBank.id,
                              isExpanded: true,
                              dropdownColor: const Color(0xFF0E4429),
                              icon: const Icon(
                                LucideIcons.chevronDown,
                                size: 14,
                                color: Colors.white70,
                              ),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                              items: bankOptions.isEmpty
                                  ? const [
                                      DropdownMenuItem(
                                        value: '',
                                        child: Text('No Account Available'),
                                      ),
                                    ]
                                  : bankOptions
                                      .map(
                                        (b) => DropdownMenuItem(
                                          value: b.id,
                                          child: Text(
                                            b.label,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _selectedBankId = v);
                                }
                              },
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.clipboardList,
                                size: 13,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Matched List  ${_matchedIds.length}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.of(context).pop(),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              LucideIcons.x,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    );

                    if (constraints.maxWidth < 740) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleRow,
                          const SizedBox(height: 10),
                          rightControls,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: titleRow),
                        const SizedBox(width: 12),
                        rightControls,
                      ],
                    );
                  },
                ),
              ),

              // Body
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isMobile ? 14 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Sub-header strip
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Currently Reconciling:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFFA7F3D0),
                                  ),
                                ),
                                child: Text(
                                  selectedBank.label,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF166534),
                                  ),
                                ),
                              ),
                              Text(
                                '(Ledger Balance: ₹${selectedBank.balance.toStringAsFixed(2)})',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'Pending: ${pendingTxs.length} platform records',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Upload Statement Box
                      InkWell(
                        onTap: _pickStatementFile,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF93C5FD),
                              style: BorderStyle.solid,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  LucideIcons.upload,
                                  size: 16,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _uploadedFileName != null
                                          ? 'Uploaded: $_uploadedFileName'
                                          : 'Upload statement for ${selectedBank.label}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      'Browse statement file (.csv, .xlsx, .xls, .pdf) from your device',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 3-Step Pill Bar
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _stepTab(0, '1  OVERALL'),
                              _stepTab(
                                1,
                                '2  PLATFORM SALES & TRANSACTION HISTORY (${filteredPlatformTxs.length})',
                              ),
                              _stepTab(
                                2,
                                '3  BANK STATEMENT (UPLOADED DATA)',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Period Filters
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          if (_activeTab == 0 || _activeTab == 2)
                            _periodChip(
                              'STATEMENT PERIOD:',
                              _statementPeriod,
                              (v) => setState(() => _statementPeriod = v),
                            ),
                          if (_activeTab == 0 || _activeTab == 1)
                            _periodChip(
                              'PLATFORM PERIOD:',
                              _platformPeriod,
                              (v) => setState(() => _platformPeriod = v),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Tab Body
                      if (_activeTab == 2)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 36,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Center(
                            child: Text(
                              _uploadedFileName != null
                                  ? 'Statement "$_uploadedFileName" loaded.'
                                  : 'No bank statement uploaded yet. Upload a .csv, .xlsx, .xls, or .pdf file above.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        )
                      else if (_activeTab == 1)
                        if (filteredPlatformTxs.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 36),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: const Center(
                              child: Text(
                                'No platform transactions found for this account.',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          )
                        else
                          ...filteredPlatformTxs.take(30).map((tx) {
                            final isCredit = tx.isIncome;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tx.displayTitle,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF0F172A),
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '₹${tx.amount.toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: isCredit
                                                ? const Color(0xFF059669)
                                                : const Color(0xFFDC2626),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isCredit
                                              ? const Color(0xFFDCFCE7)
                                              : const Color(0xFFFEE2E2),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${tx.displayReference} • ${isCredit ? 'Credit' : 'Debit'}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: isCredit
                                                ? const Color(0xFF166534)
                                                : const Color(0xFFDC2626),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tx.formattedDate,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          })
                      else if (pendingTxs.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Center(
                            child: Text(
                              'No pending transactions to reconcile.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        )
                      else
                        ...pendingTxs.take(15).map((tx) {
                          final isCredit = tx.isIncome;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFBBF7D0),
                              ),
                            ),
                            child: LayoutBuilder(
                              builder: (context, c) {
                                final stack = c.maxWidth < 600;
                                final info = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.displayTitle,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '₹${tx.amount.toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: isCredit
                                                ? const Color(0xFF059669)
                                                : const Color(0xFFDC2626),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isCredit
                                                ? const Color(0xFFDCFCE7)
                                                : const Color(0xFFFEE2E2),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            isCredit ? 'Credit' : 'Debit',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: isCredit
                                                  ? const Color(0xFF166534)
                                                  : const Color(0xFFDC2626),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          tx.formattedDate,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );

                                final actions = Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: () => setState(
                                        () => _matchedIds.add(tx.id.toString()),
                                      ),
                                      icon: const Icon(
                                        LucideIcons.check,
                                        size: 13,
                                      ),
                                      label: const Text(
                                        'Match',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF059669),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: () => setState(
                                        () => _rejectedIds.add(tx.id.toString()),
                                      ),
                                      icon: const Icon(
                                        LucideIcons.x,
                                        size: 13,
                                        color: Color(0xFFDC2626),
                                      ),
                                      label: const Text(
                                        'Reject',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                          color: Color(0xFFFCA5A5),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ],
                                );

                                if (stack) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      info,
                                      const SizedBox(height: 10),
                                      actions,
                                    ],
                                  );
                                }

                                return Row(
                                  children: [
                                    Expanded(child: info),
                                    const SizedBox(width: 12),
                                    actions,
                                  ],
                                );
                              },
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),

              // Footer
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 14 : 20,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: isMobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(
                                  LucideIcons.shieldCheck,
                                  size: 14,
                                  color: Color(0xFF059669),
                                ),
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Reconciliation changes are preserved in active session state.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0F172A),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Close Workspace',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          const Icon(
                            LucideIcons.shieldCheck,
                            size: 14,
                            color: Color(0xFF059669),
                          ),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Reconciliation changes are preserved in active session state.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0F172A),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Close Workspace',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepTab(int index, String label) {
    final active = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0E4429) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _periodChip(
    String label,
    String value,
    ValueChanged<String> onChanged,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.calendar, size: 13, color: Color(0xFF64748B)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(width: 8),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isDense: true,
              icon: const Icon(
                LucideIcons.chevronDown,
                size: 13,
                color: Color(0xFF64748B),
              ),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
              items: const ['All Dates', 'This Month', 'Last 30 Days']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}
