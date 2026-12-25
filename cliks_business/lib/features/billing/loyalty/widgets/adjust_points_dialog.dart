import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/loyalty_models.dart';
import '../providers/loyalty_state_provider.dart';

/// Manual Credit / Debit Loyalty Points Modal matching Reference Screenshot 3,
/// backed by `POST /loyalty/customers/:customerId/adjust`.
class AdjustLoyaltyPointsDialog extends ConsumerStatefulWidget {
  const AdjustLoyaltyPointsDialog({super.key, required this.customer});

  final LoyaltyCustomerModel customer;

  static Future<void> show(
    BuildContext context, {
    required LoyaltyCustomerModel customer,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdjustLoyaltyPointsDialog(customer: customer),
    );
  }

  @override
  ConsumerState<AdjustLoyaltyPointsDialog> createState() =>
      _AdjustLoyaltyPointsDialogState();
}

class _AdjustLoyaltyPointsDialogState
    extends ConsumerState<AdjustLoyaltyPointsDialog> {
  static const List<String> _reasons = [
    'Customer goodwill / appreciation',
    'Festival / promotional bonus',
    'Invoice correction',
    'Manual redemption / return reversal',
    'Other',
  ];

  bool _isCredit = true;
  final _ptsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _selectedReason = _reasons.first;
  String? _error;

  @override
  void dispose() {
    _ptsCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pts = int.tryParse(_ptsCtrl.text.trim()) ?? 0;
    final notes = _notesCtrl.text.trim();
    final combinedReason =
        notes.isEmpty ? _selectedReason : '$_selectedReason - $notes';

    if (pts <= 0) {
      setState(() => _error = 'Enter a valid positive points amount.');
      return;
    }
    if (!_isCredit && pts > widget.customer.pointsBalance) {
      setState(
        () => _error =
            'Cannot deduct $pts pts; customer balance is ${widget.customer.pointsBalance} pts.',
      );
      return;
    }

    setState(() => _error = null);
    try {
      final newBal = await ref
          .read(loyaltyStateProvider.notifier)
          .adjustCustomerPoints(
            customer: widget.customer,
            points: pts,
            type: _isCredit ? 'credit' : 'debit',
            reason: combinedReason,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_isCredit ? 'Credited +$pts' : 'Deducted -$pts'} pts for ${widget.customer.name}. New balance: $newBal pts.',
          ),
          backgroundColor: const Color(0xFF15803D),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = ref
        .watch(loyaltyStateProvider)
        .busyCustomerIds
        .contains(widget.customer.customerId);
    final phoneLabel =
        widget.customer.phone.isEmpty ? 'No phone' : widget.customer.phone;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      LucideIcons.slidersHorizontal,
                      size: 18,
                      color: Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Adjust Points Balance',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Customer: ${widget.customer.name} ($phoneLabel)',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 17),
                    onPressed:
                        isBusy ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Current Points Balance:',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${widget.customer.pointsBalance} pts',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              const Text(
                'ADJUSTMENT ACTION',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF475569),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap:
                          isBusy ? null : () => setState(() => _isCredit = true),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: _isCredit
                              ? const Color(0xFFECFDF5)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _isCredit
                                ? const Color(0xFF22C55E)
                                : const Color(0xFFE2E8F0),
                            width: _isCredit ? 1.5 : 1,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '+ Credit Points (+)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _isCredit
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap:
                          isBusy ? null : () => setState(() => _isCredit = false),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: !_isCredit
                              ? const Color(0xFFFEF2F2)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: !_isCredit
                                ? const Color(0xFFEF4444)
                                : const Color(0xFFE2E8F0),
                            width: !_isCredit ? 1.5 : 1,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '− Deduct Points (-)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: !_isCredit
                                  ? const Color(0xFFB91C1C)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                _isCredit ? 'POINTS TO ADD *' : 'POINTS TO DEDUCT *',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF475569),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _ptsCtrl,
                enabled: !isBusy,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'e.g. 50',
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'ADJUSTMENT REASON',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF475569),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _selectedReason,
                isExpanded: true,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: _reasons
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(r, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: isBusy
                    ? null
                    : (v) {
                        if (v != null) setState(() => _selectedReason = v);
                      },
              ),
              const SizedBox(height: 14),
              const Text(
                'NOTES (OPTIONAL)',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF475569),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _notesCtrl,
                enabled: !isBusy,
                decoration: InputDecoration(
                  hintText: 'Internal memo or audit reference',
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed:
                        isBusy ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF334155),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: isBusy ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isCredit
                          ? const Color(0xFF166534)
                          : const Color(0xFFB91C1C),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      isBusy
                          ? 'Saving...'
                          : (_isCredit ? 'Confirm Credit' : 'Confirm Debit'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
