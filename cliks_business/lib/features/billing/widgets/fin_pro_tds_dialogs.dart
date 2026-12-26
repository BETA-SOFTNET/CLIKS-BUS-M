import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TdsHistoryDialog extends StatefulWidget {
  final List<Map<String, dynamic>> entries;
  final VoidCallback? onChanged;
  final Future<void> Function(Map<String, dynamic> entry)? onDelete;

  const TdsHistoryDialog({
    super.key,
    required this.entries,
    this.onChanged,
    this.onDelete,
  });

  @override
  State<TdsHistoryDialog> createState() => _TdsHistoryDialogState();
}

class _TdsHistoryDialogState extends State<TdsHistoryDialog> {
  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 640;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 520),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 16 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.history,
                    size: 18,
                    color: Color(0xFF1E3A8A),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'TDS Calculation History',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 17,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 680,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            border: Border(
                              bottom: BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Expanded(flex: 2, child: Text('Client Name', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('FY', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(flex: 2, child: Text('Section', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(flex: 2, child: Text('Base Amount', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(flex: 2, child: Text('TDS Amount', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(flex: 2, child: Text('Payment Date', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('Actions', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                            ],
                          ),
                        ),
                        if (widget.entries.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 34),
                            child: Center(
                              child: Text(
                                'No TDS calculations saved yet. Use the calculator to record entries.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontStyle: FontStyle.italic,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          )
                        else
                          ...List.generate(widget.entries.length, (i) {
                            final e = widget.entries[i];
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFFF1F5F9)),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(flex: 2, child: Text(e['client'].toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                                  Expanded(child: Text(e['fy'].toString(), style: const TextStyle(fontSize: 11.5))),
                                  Expanded(flex: 2, child: Text(e['section'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5))),
                                  Expanded(flex: 2, child: Text('₹${e['base']}', style: const TextStyle(fontSize: 12))),
                                  Expanded(flex: 2, child: Text('₹${e['tds']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF15803D)))),
                                  Expanded(flex: 2, child: Text(e['date'].toString(), style: const TextStyle(fontSize: 11.5))),
                                  Expanded(
                                    child: IconButton(
                                      onPressed: () async {
                                        final removed = widget.entries[i];
                                        setState(() => widget.entries.removeAt(i));
                                        if (widget.onDelete != null) {
                                          await widget.onDelete!(removed);
                                        }
                                        widget.onChanged?.call();
                                      },
                                      icon: const Icon(LucideIcons.trash2, size: 14, color: Color(0xFFEF4444)),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TdsCalculatorDialog extends StatefulWidget {
  final String clientName;

  const TdsCalculatorDialog({super.key, required this.clientName});

  @override
  State<TdsCalculatorDialog> createState() => _TdsCalculatorDialogState();
}

class _TdsCalculatorDialogState extends State<TdsCalculatorDialog> {
  final _amountController = TextEditingController();
  final _dateController = TextEditingController(text: '15/12/2026');

  String _fy = '2026-27';
  String _residentialStatus = 'Resident';
  String _recipientCategory = 'Individual/HUF';
  bool _panNotAvailable = false;
  String _section = '194C - Payment to Contractors (Single)';
  String _surcharge = 'Nil';
  double? _computedTds;
  double? _computedRate;

  static const Map<String, ({String threshold, double indRate, double coRate})>
      _sections = {
    '194C - Payment to Contractors (Single)': (
      threshold: '₹ 30,000 (Single) / ₹ 1,00,000 (Agg)',
      indRate: 1.0,
      coRate: 2.0,
    ),
    '194J - Professional / Technical Fees': (
      threshold: '₹ 30,000 (Annual Aggregate)',
      indRate: 10.0,
      coRate: 10.0,
    ),
    '194I - Rent (Land / Building / Furniture)': (
      threshold: '₹ 2,40,000 (Annual Aggregate)',
      indRate: 10.0,
      coRate: 10.0,
    ),
    '194H - Commission or Brokerage': (
      threshold: '₹ 15,000 (Annual Aggregate)',
      indRate: 5.0,
      coRate: 5.0,
    ),
  };

  @override
  void dispose() {
    _amountController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _fy = '2026-27';
      _residentialStatus = 'Resident';
      _recipientCategory = 'Individual/HUF';
      _panNotAvailable = false;
      _section = '194C - Payment to Contractors (Single)';
      _surcharge = 'Nil';
      _amountController.clear();
      _dateController.text = '15/12/2026';
      _computedTds = null;
      _computedRate = null;
    });
  }

  void _calculateAndSave() {
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    if (amount <= 0) return;

    final secInfo = _sections[_section]!;
    double rate = _recipientCategory == 'Individual/HUF'
        ? secInfo.indRate
        : secInfo.coRate;
    if (_panNotAvailable && rate < 20.0) {
      rate = 20.0;
    }
    final surchargeMult = _surcharge == '10%'
        ? 1.10
        : _surcharge == '15%'
            ? 1.15
            : 1.0;
    final tds = (amount * (rate / 100.0)) * surchargeMult;

    setState(() {
      _computedRate = rate;
      _computedTds = tds;
    });

    Navigator.pop(context, <String, dynamic>{
      'client': widget.clientName,
      'fy': _fy,
      'section': _section.split(' - ').first,
      'base': amount.toStringAsFixed(0),
      'tds': tds.toStringAsFixed(0),
      'rate': '${rate.toStringAsFixed(1)}%',
      'date': _dateController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final threshold = _sections[_section]?.threshold ?? '';

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 16 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.calculator,
                    size: 18,
                    color: Color(0xFF1E3A8A),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'TDS Calculator (Temporary Implementation)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, size: 17, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _dropdownField(
                      'FINANCIAL YEAR',
                      _fy,
                      const ['2026-27', '2025-26', '2024-25'],
                      (v) => setState(() => _fy = v ?? '2026-27'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _dropdownField(
                      'RESIDENTIAL STATUS',
                      _residentialStatus,
                      const ['Resident', 'Non-Resident'],
                      (v) =>
                          setState(() => _residentialStatus = v ?? 'Resident'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: _dropdownField(
                      'RECIPIENT CATEGORY',
                      _recipientCategory,
                      const ['Individual/HUF', 'Company / Firm'],
                      (v) => setState(
                        () => _recipientCategory = v ?? 'Individual/HUF',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () =>
                          setState(() => _panNotAvailable = !_panNotAvailable),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _panNotAvailable,
                              onChanged: (v) => setState(
                                () => _panNotAvailable = v ?? false,
                              ),
                            ),
                            const Expanded(
                              child: Text(
                                'PAN Not Available (Sec 206AA)',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _dropdownField(
                'SECTION / DESCRIPTION',
                _section,
                _sections.keys.toList(),
                (v) => setState(
                  () => _section = v ?? '194C - Payment to Contractors (Single)',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'AMOUNT PAID / CREDITED (₹)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _amountController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: _dec('e.g. 50000'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DATE OF PAYMENT / CREDIT',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _dateController,
                          decoration: _dec('DD/MM/YYYY'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'THRESHOLD LIMIT',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            threshold,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _dropdownField(
                      'SURCHARGE RATE',
                      _surcharge,
                      const ['Nil', '10%', '15%'],
                      (v) => setState(() => _surcharge = v ?? 'Nil'),
                    ),
                  ),
                ],
              ),
              if (_computedTds != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Text(
                    'Calculated TDS (${_computedRate?.toStringAsFixed(1)}%): ₹${_computedTds?.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _reset,
                    child: const Text('Reset'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _calculateAndSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D4ED8),
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    child: const Text('Calculate'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dropdownField(
    String label,
    String value,
    List<String> items,
    ValueChanged<String?> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          onChanged: onChanged,
          decoration: _dec(''),
          items: items
              .map(
                (i) => DropdownMenuItem(
                  value: i,
                  child: Text(
                    i,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  InputDecoration _dec(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }
}
