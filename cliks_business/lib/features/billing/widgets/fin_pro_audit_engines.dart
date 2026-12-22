import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../widgets/app_ui_kit.dart';
import '../audit_center/providers/ca_state_provider.dart';

String _formatInr(num amount) {
  final isNeg = amount < 0;
  final val = amount.abs().round().toString();
  if (val.length <= 3) return '${isNeg ? '-' : ''}₹$val';
  final last3 = val.substring(val.length - 3);
  var rest = val.substring(0, val.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${isNeg ? '-' : ''}₹${parts.join(',')},$last3';
}

// ═══════════════════════════════════════════════════════════════
// 1. SMART VOUCHING & AUDIT SAMPLER (SA 530)
// ═══════════════════════════════════════════════════════════════
class SmartVouchingEngineCard extends ConsumerStatefulWidget {
  final bool isMobile;

  const SmartVouchingEngineCard({super.key, required this.isMobile});

  @override
  ConsumerState<SmartVouchingEngineCard> createState() =>
      _SmartVouchingEngineCardState();
}

class _SmartVouchingEngineCardState
    extends ConsumerState<SmartVouchingEngineCard> {
  final TextEditingController _materialityCtrl =
      TextEditingController(text: '5000');
  bool _isScanning = false;

  final List<Map<String, dynamic>> _vouchers = [
    {
      'party': 'Utilities',
      'category': 'Utilities',
      'date': '2026-12-13',
      'amount': 0,
      'status': 'Routine Check',
      'vouched': false,
      'flagged': false,
    },
    {
      'party': 'General',
      'category': 'General',
      'date': '2026-12-13',
      'amount': 0,
      'status': 'Routine Check',
      'vouched': false,
      'flagged': false,
    },
    {
      'party': 'General',
      'category': 'General',
      'date': '2026-12-13',
      'amount': 0,
      'status': 'Routine Check',
      'vouched': false,
      'flagged': false,
    },
    {
      'party': 'Rent & Utilities',
      'category': 'Rent & Utilities',
      'date': '2026-11-11',
      'amount': 5000,
      'status': 'Sampled (High Value)',
      'vouched': false,
      'flagged': false,
    },
  ];

  @override
  void dispose() {
    _materialityCtrl.dispose();
    super.dispose();
  }

  int get _materiality => int.tryParse(_materialityCtrl.text.trim()) ?? 5000;

  Future<void> _runScan() async {
    if (_isScanning) return;
    final threshold = _materiality;
    setState(() => _isScanning = true);
    try {
      final result = await ref
          .read(caStateProvider.notifier)
          .runComplianceScan(materiality: threshold);
      if (!mounted) return;
      setState(() {
        for (final v in _vouchers) {
          final amt = (v['amount'] as int?) ?? 0;
          if (v['flagged'] == true) {
            v['status'] = 'Flagged Anomaly';
          } else if (v['vouched'] == true) {
            v['status'] = 'Vouched & Verified';
          } else {
            v['status'] =
                amt >= threshold ? 'Sampled (High Value)' : 'Routine Check';
          }
        }
      });
      AppSnackbar.show(
        context,
        'Compliance scan completed: ${result.compliance}% ${result.status} (${result.itemsChecked} items checked).',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Compliance scan failed: $e',
        type: SnackType.error,
      );
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final threshold = _materiality;
    final caState = ref.watch(caStateProvider);
    final scan = caState.complianceScan.data;
    final hasScan = caState.complianceScan.isLoaded;
    final total = _vouchers.length;
    final highValue =
        _vouchers.where((v) => ((v['amount'] as int?) ?? 0) >= threshold).length;
    final vouched = _vouchers.where((v) => v['vouched'] == true).length;
    final flagged = hasScan
        ? scan.issues
        : _vouchers.where((v) => v['flagged'] == true).length;
    final anomalyValue = hasScan
        ? '${scan.compliance}% ${scan.status}'
        : '$flagged Flagged';

    final table = Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: const Row(
            children: [
              Expanded(flex: 2, child: Text('Party / Narration', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Category', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Date', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(child: Text('Amount', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Audit Classification', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Vouching Action', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
            ],
          ),
        ),
        ..._vouchers.map((v) {
          final isHigh = v['status'].toString().contains('High Value');
          final isVouched = v['vouched'] == true;
          final isFlagged = v['flagged'] == true;
          final badgeBg = isFlagged
              ? const Color(0xFFFEE2E2)
              : isVouched
                  ? const Color(0xFFDCFCE7)
                  : isHigh
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFF1F5F9);
          final badgeFg = isFlagged
              ? const Color(0xFFDC2626)
              : isVouched
                  ? const Color(0xFF15803D)
                  : isHigh
                      ? const Color(0xFFB45309)
                      : const Color(0xFF475569);

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    v['party'].toString(),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    v['category'].toString(),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    v['date'].toString(),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ),
                Expanded(
                  child: Text(
                    _formatInr(v['amount'] as int),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        v['status'].toString(),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: badgeFg,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => setState(() {
                          v['vouched'] = true;
                          v['flagged'] = false;
                          v['status'] = 'Vouched & Verified';
                        }),
                        icon: const Icon(LucideIcons.checkCircle2, size: 12),
                        label: const Text('Vouch', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF15803D),
                          side: const BorderSide(color: Color(0xFFBBF7D0)),
                          backgroundColor: isVouched
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFF0FDF4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() {
                          v['flagged'] = true;
                          v['vouched'] = false;
                          v['status'] = 'Flagged Anomaly';
                        }),
                        icon: const Icon(LucideIcons.triangleAlert, size: 12),
                        label: const Text('Flag', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          backgroundColor: isFlagged
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFFEF2F2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(widget.isMobile ? 14 : 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(LucideIcons.search, size: 16, color: Color(0xFF475569)),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Smart Vouching & Audit Sampler (SA 530)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Stratified materiality sampling, documentary proof check, and anomaly detection over ledger transactions.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Flexible(
                          child: Text(
                            'Materiality (₹): ',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                          ),
                        ),
                        SizedBox(
                          width: 56,
                          child: TextField(
                            controller: _materialityCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(vertical: 4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isScanning ? null : _runScan,
                    icon: const Icon(LucideIcons.refreshCw, size: 13),
                    label: Text(
                      _isScanning ? 'Scanning...' : 'Run AI Voucher Scan',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF166534),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              _kpiBox('TOTAL LEDGER VOUCHERS', '$total', const Color(0xFF0F172A)),
              _kpiBox(
                'HIGH-VALUE SAMPLES (≥ ${_formatInr(threshold)})',
                '$highValue',
                const Color(0xFFD97706),
              ),
              _kpiBox('VERIFIED / VOUCHED', '$vouched', const Color(0xFF15803D)),
              _kpiBox(
                'ANOMALY SCORE / FLAGGED',
                anomalyValue,
                hasScan && scan.issues == 0
                    ? const Color(0xFF15803D)
                    : const Color(0xFFDC2626),
              ),
            ];
            if (constraints.maxWidth >= 700) {
              return Row(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    Expanded(child: cards[i]),
                    if (i < cards.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            }
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[1]),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: cards[2]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[3]),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: widget.isMobile
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: 780, child: table),
                )
              : table,
        ),
      ],
    );
  }

  Widget _kpiBox(String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 2. FIXED ASSET & DEPRECIATION REGISTER (SCHED II VS IT ACT)
// ═══════════════════════════════════════════════════════════════
class FixedAssetDepreciationCard extends StatefulWidget {
  final bool isMobile;
  final List<String> clientNames;

  const FixedAssetDepreciationCard({
    super.key,
    required this.isMobile,
    required this.clientNames,
  });

  @override
  State<FixedAssetDepreciationCard> createState() =>
      _FixedAssetDepreciationCardState();
}

class _FixedAssetDepreciationCardState
    extends State<FixedAssetDepreciationCard> {
  final _descCtrl = TextEditingController();
  final _costCtrl = TextEditingController(text: '150000');

  late String _client;
  String _block = 'Computers & Software';
  bool _lessThan180Days = false;

  static const Map<String, ({int itRate, double slmRate})> _blocks = {
    'Computers & Software': (itRate: 40, slmRate: 31.67),
    'Furniture & Fixtures': (itRate: 5, slmRate: 4.75),
    'Plant & Machinery': (itRate: 15, slmRate: 9.5),
  };

  final List<Map<String, dynamic>> _assets = [
    {
      'name': 'Enterprise Audit Workstations (5 Units)',
      'subtitle': 'Practice Block • Computers & Software',
      'rate': '40%',
      'cost': 450000,
      'schedII': 142500,
      'itAct': 180000,
      'closing': 270000,
      'diff': '₹37,500 (DTL)',
    },
    {
      'name': 'Office Modular Furnishing & HVAC',
      'subtitle': 'Practice Block • Furniture & Fixtures',
      'rate': '5%',
      'cost': 280000,
      'schedII': 13300,
      'itAct': 14000,
      'closing': 266000,
      'diff': '₹700 (DTL)',
    },
  ];

  @override
  void initState() {
    super.initState();
    _client = widget.clientNames.isNotEmpty ? widget.clientNames.first : 'rohan';
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  void _addBlock() {
    final desc = _descCtrl.text.trim();
    final cost = int.tryParse(_costCtrl.text.trim()) ?? 0;
    if (desc.isEmpty || cost <= 0) {
      AppSnackbar.show(
        context,
        'Enter asset description and valid cost.',
        type: SnackType.warning,
      );
      return;
    }
    final rates = _blocks[_block]!;
    final halfFactor = _lessThan180Days ? 0.5 : 1.0;
    final itDep = (cost * (rates.itRate / 100.0) * halfFactor).round();
    final slmDep = (cost * (rates.slmRate / 100.0) * halfFactor).round();
    final closing = cost - itDep;
    final diff = (itDep - slmDep).abs();
    final tag = itDep >= slmDep ? 'DTL' : 'DTA';

    setState(() {
      _assets.add({
        'name': desc,
        'subtitle': '$_client • $_block',
        'rate': '${rates.itRate}%',
        'cost': cost,
        'schedII': slmDep,
        'itAct': itDep,
        'closing': closing,
        'diff': '${_formatInr(diff)} ($tag)',
      });
      _descCtrl.clear();
    });
  }

  void _exportCsv() {
    final buf = StringBuffer()
      ..writeln('Asset,Block,Rate,Gross Cost,Sched II,IT Act,Closing WDV,DTA/DTL');
    for (final a in _assets) {
      buf.writeln(
        '${a['name']},${a['subtitle']},${a['rate']},${a['cost']},${a['schedII']},${a['itAct']},${a['closing']},${a['diff']}',
      );
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    AppSnackbar.show(
      context,
      'Depreciation schedule (${_assets.length} blocks) copied as CSV.',
      type: SnackType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final grossBlock =
        _assets.fold<int>(0, (s, a) => s + ((a['cost'] as int?) ?? 0));
    final itTotal =
        _assets.fold<int>(0, (s, a) => s + ((a['itAct'] as int?) ?? 0));
    final schedTotal =
        _assets.fold<int>(0, (s, a) => s + ((a['schedII'] as int?) ?? 0));

    final clientOptions =
        widget.clientNames.isNotEmpty ? widget.clientNames : ['rohan'];
    if (!clientOptions.contains(_client)) _client = clientOptions.first;

    final table = Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: const Row(
            children: [
              Expanded(flex: 3, child: Text('Asset & Entity', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(child: Text('Block Rate', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Gross Cost', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Sched II (SLM)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('IT Act (WDV)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Closing WDV', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('DTA/DTL Diff', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
            ],
          ),
        ),
        ..._assets.map((a) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a['name'].toString(),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        a['subtitle'].toString(),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Text(
                    a['rate'].toString(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _formatInr(a['cost'] as int),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _formatInr(a['schedII'] as int),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _formatInr(a['itAct'] as int),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _formatInr(a['closing'] as int),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    a['diff'].toString(),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFD97706),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(widget.isMobile ? 14 : 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Row(
                    children: [
                      Icon(LucideIcons.building, size: 16, color: Color(0xFF166534)),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Fixed Asset & Depreciation Register (Sched II vs IT Act)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Computes dual depreciation under Companies Act 2013 Schedule II and Income Tax Act Section 32 (including 180-day half-rate rule).',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _exportCsv,
                icon: const Icon(LucideIcons.download, size: 14),
                label: const Text(
                  'Export Schedule CSV',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: EdgeInsets.all(widget.isMobile ? 14 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: widget.isMobile ? double.infinity : 150,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('CLIENT ENTITY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      initialValue: _client,
                      isExpanded: true,
                      onChanged: (v) => setState(() => _client = v ?? _client),
                      decoration: _dec(''),
                      items: clientOptions
                          .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: widget.isMobile ? double.infinity : 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ASSET DESCRIPTION *', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _descCtrl,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: _dec('e.g. Server Rack, CNC U'),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: widget.isMobile ? double.infinity : 190,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('BLOCK OF ASSETS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      initialValue: _block,
                      isExpanded: true,
                      onChanged: (v) => setState(() => _block = v ?? _block),
                      decoration: _dec(''),
                      items: _blocks.keys
                          .map((b) => DropdownMenuItem(value: b, child: Text(b, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: widget.isMobile ? double.infinity : 150,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ADDITION COST (₹) *', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _costCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(fontSize: 12.5),
                      decoration: _dec('150000'),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => setState(() => _lessThan180Days = !_lessThan180Days),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: _lessThan180Days,
                      onChanged: (v) => setState(() => _lessThan180Days = v ?? false),
                    ),
                    const Flexible(
                      child: Text(
                        'Put to use < 180 days (50%)',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _addBlock,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text(
                  'Add Block',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              _statCard('GROSS ASSET BLOCK', _formatInr(grossBlock), const Color(0xFF0F172A)),
              _statCard('IT ACT SEC 32 DEPRECIATION', _formatInr(itTotal), const Color(0xFF15803D)),
              _statCard('COMPANIES ACT SCHED II DEP.', _formatInr(schedTotal), const Color(0xFF2563EB)),
            ];
            if (constraints.maxWidth >= 680) {
              return Row(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    Expanded(child: cards[i]),
                    if (i < cards.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            }
            return Column(
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  cards[i],
                  if (i < cards.length - 1) const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: widget.isMobile
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: 820, child: table),
                )
              : table,
        ),
      ],
    );
  }

  Widget _statCard(String label, String value, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 3. DIRECT BANK BRS RECONCILIATION ENGINE
// ═══════════════════════════════════════════════════════════════
class DirectBankBrsEngineCard extends StatefulWidget {
  final bool isMobile;
  final List<String> clientNames;

  const DirectBankBrsEngineCard({
    super.key,
    required this.isMobile,
    required this.clientNames,
  });

  @override
  State<DirectBankBrsEngineCard> createState() =>
      _DirectBankBrsEngineCardState();
}

class _DirectBankBrsEngineCardState extends State<DirectBankBrsEngineCard> {
  final _cashBookCtrl = TextEditingController(text: '500000');
  final _bankStmtCtrl = TextEditingController(text: '535000');
  final _itemCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '5000');

  late String _client;
  String _adjType = 'Less: Unpresented Cheque';

  final List<Map<String, dynamic>> _entries = [
    {
      'particular': 'Cheque #4421 issued to vendor (not yet presented)',
      'type': 'Less: Unpresented Cheque',
      'amount': 45000,
    },
    {
      'particular': 'NEFT customer deposit in clearing',
      'type': 'Add: Uncredited Deposit',
      'amount': 10000,
    },
  ];

  @override
  void initState() {
    super.initState();
    _client = widget.clientNames.isNotEmpty ? widget.clientNames.first : 'rohan';
  }

  @override
  void dispose() {
    _cashBookCtrl.dispose();
    _bankStmtCtrl.dispose();
    _itemCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _cashBook => int.tryParse(_cashBookCtrl.text.trim()) ?? 0;
  int get _bankStmt => int.tryParse(_bankStmtCtrl.text.trim()) ?? 0;

  int get _reconciledBalance {
    int bal = _bankStmt;
    for (final e in _entries) {
      final amt = (e['amount'] as int?) ?? 0;
      if (e['type'].toString().startsWith('Less:')) {
        bal -= amt;
      } else {
        bal += amt;
      }
    }
    return bal;
  }

  void _addEntry() {
    final p = _itemCtrl.text.trim();
    final amt = int.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (p.isEmpty || amt <= 0) {
      AppSnackbar.show(
        context,
        'Enter reconciling item and valid amount.',
        type: SnackType.warning,
      );
      return;
    }
    setState(() {
      _entries.add({'particular': p, 'type': _adjType, 'amount': amt});
      _itemCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reconciled = _reconciledBalance;
    final variance = reconciled - _cashBook;
    final isBalanced = variance == 0;
    final clientOptions =
        widget.clientNames.isNotEmpty ? widget.clientNames : ['rohan'];
    if (!clientOptions.contains(_client)) _client = clientOptions.first;

    final table = Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: const Row(
            children: [
              Expanded(flex: 4, child: Text('Reconciling Particular', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Impact Type', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(flex: 2, child: Text('Amount', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
              Expanded(child: Text('Action', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
            ],
          ),
        ),
        ...List.generate(_entries.length, (idx) {
          final e = _entries[idx];
          final isLess = e['type'].toString().startsWith('Less:');
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    e['particular'].toString(),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isLess
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFDBEAFE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        e['type'].toString(),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isLess
                              ? const Color(0xFFB45309)
                              : const Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _formatInr(e['amount'] as int),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      onPressed: () => setState(() => _entries.removeAt(idx)),
                      icon: const Icon(
                        LucideIcons.trash2,
                        size: 14,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(widget.isMobile ? 14 : 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Row(
                    children: [
                      Icon(LucideIcons.landmark, size: 16, color: Color(0xFF166534)),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Direct Bank BRS Reconciliation Engine',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Reconcile Cash Book balances against live Bank Statement figures, tracking unpresented cheques and deposits in transit.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              SizedBox(
                width: widget.isMobile ? double.infinity : 150,
                child: DropdownButtonFormField<String>(
                  initialValue: _client,
                  isExpanded: true,
                  onChanged: (v) => setState(() => _client = v ?? _client),
                  decoration: _dec(''),
                  items: clientOptions
                      .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12.5))))
                      .toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              _editableBalanceCard('CASH BOOK BALANCE (₹)', _cashBookCtrl),
              _editableBalanceCard('BANK STATEMENT BALANCE (₹)', _bankStmtCtrl),
              _readBalanceCard(
                'RECONCILED BANK BALANCE',
                _formatInr(reconciled),
                const Color(0xFF2563EB),
                Colors.white,
                const Color(0xFFE2E8F0),
              ),
              _readBalanceCard(
                'UNRECONCILED VARIANCE',
                isBalanced
                    ? '✓ ₹0 Balanced'
                    : '${_formatInr(variance)} Variance',
                isBalanced
                    ? const Color(0xFF15803D)
                    : const Color(0xFFDC2626),
                isBalanced
                    ? const Color(0xFFF0FDF4)
                    : const Color(0xFFFEF2F2),
                isBalanced
                    ? const Color(0xFFBBF7D0)
                    : const Color(0xFFFECACA),
              ),
            ];
            if (constraints.maxWidth >= 740) {
              return Row(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    Expanded(child: cards[i]),
                    if (i < cards.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            }
            return Column(
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  cards[i],
                  if (i < cards.length - 1) const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Container(
          padding: EdgeInsets.all(widget.isMobile ? 14 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: widget.isMobile ? double.infinity : 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('RECONCILING ITEM / PARTICULARS *', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _itemCtrl,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: _dec('e.g. Cheque #8901 issued to supplier...'),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: widget.isMobile ? double.infinity : 220,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ADJUSTMENT TYPE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      initialValue: _adjType,
                      isExpanded: true,
                      onChanged: (v) => setState(() => _adjType = v ?? _adjType),
                      decoration: _dec(''),
                      items: const [
                        'Less: Unpresented Cheque',
                        'Add: Uncredited Deposit',
                        'Less: Bank Charges',
                      ]
                          .map((t) => DropdownMenuItem(value: t, child: Text(t, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))))
                          .toList(),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: widget.isMobile ? double.infinity : 140,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('AMOUNT (₹) *', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(fontSize: 12.5),
                      decoration: _dec('5000'),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _addEntry,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text(
                  'Add Entry',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: widget.isMobile
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: 680, child: table),
                )
              : table,
        ),
      ],
    );
  }

  Widget _editableBalanceCard(String label, TextEditingController ctrl) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            decoration: _dec('0'),
          ),
        ],
      ),
    );
  }

  Widget _readBalanceCard(
    String label,
    String value,
    Color textColor,
    Color bgColor,
    Color borderColor,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: textColor == const Color(0xFF15803D)
                  ? textColor
                  : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }
}
