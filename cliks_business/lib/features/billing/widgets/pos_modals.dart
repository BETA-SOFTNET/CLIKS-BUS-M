import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PosRegisteredCustomer {
  final String id;
  final String custCode;
  final String name;
  final String phone;
  final String email;
  final int points;
  final double creditLimit;
  final double creditHeld;
  final String gstin;
  final String address;

  const PosRegisteredCustomer({
    required this.id,
    required this.custCode,
    required this.name,
    this.phone = '',
    this.email = '',
    this.points = 0,
    this.creditLimit = 50000,
    this.creditHeld = 0,
    this.gstin = '',
    this.address = '',
  });
}

class PosOrderLine {
  final String name;
  final int qty;
  final String unit;
  final double price;
  final double gstPercent;
  final String hsn;

  const PosOrderLine({
    required this.name,
    required this.qty,
    required this.unit,
    required this.price,
    this.gstPercent = 18,
    this.hsn = '—',
  });

  double get total => qty * price;
}

class PosOrderRecord {
  final String billNo;
  final DateTime createdAt;
  final String customerName;
  final String billedBy;
  final String paymentMode;
  final String status;
  final double subtotal;
  final double gstAmount;
  final double roundOff;
  final double totalAmount;
  final List<PosOrderLine> items;

  const PosOrderRecord({
    required this.billNo,
    required this.createdAt,
    required this.customerName,
    required this.billedBy,
    required this.paymentMode,
    this.status = 'PAID',
    required this.subtotal,
    required this.gstAmount,
    required this.roundOff,
    required this.totalAmount,
    required this.items,
  });
}

String formatPosInr(num amount) {
  final isNeg = amount < 0;
  final rounded = amount.abs().round();
  final str = rounded.toString();
  if (str.length <= 3) return '${isNeg ? '-' : ''}$str';
  final lastThree = str.substring(str.length - 3);
  final rest = str.substring(0, str.length - 3);
  final buf = StringBuffer();
  for (int i = 0; i < rest.length; i++) {
    if (i > 0 && (rest.length - i) % 2 == 0) buf.write(',');
    buf.write(rest[i]);
  }
  return '${isNeg ? '-' : ''}$buf,$lastThree';
}

// ═══════════════════════════════════════════════════════════════
// IMAGE 5: ADD NEW CUSTOMER MODAL
// ═══════════════════════════════════════════════════════════════

class PosAddCustomerDialog extends StatefulWidget {
  final List<PosRegisteredCustomer> existingCustomers;
  final ValueChanged<PosRegisteredCustomer> onSelectExisting;
  final ValueChanged<PosRegisteredCustomer> onRegisterNew;

  const PosAddCustomerDialog({
    super.key,
    required this.existingCustomers,
    required this.onSelectExisting,
    required this.onRegisterNew,
  });

  @override
  State<PosAddCustomerDialog> createState() => _PosAddCustomerDialogState();
}

class _PosAddCustomerDialogState extends State<PosAddCustomerDialog> {
  PosRegisteredCustomer? _chosenExisting;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _gstinCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_chosenExisting != null && _nameCtrl.text.trim().isEmpty) {
      widget.onSelectExisting(_chosenExisting!);
      Navigator.of(context).pop();
      return;
    }

    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Customer name is required.');
      return;
    }

    final codeNum = 1000 + (DateTime.now().millisecondsSinceEpoch % 8999);
    final newCust = PosRegisteredCustomer(
      id: 'cust_${DateTime.now().millisecondsSinceEpoch}',
      custCode: 'CUST-$codeNum',
      name: name,
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      gstin: _gstinCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
    );
    widget.onRegisterNew(newCust);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 460,
          constraints: const BoxConstraints(maxWidth: 480),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Icon(LucideIcons.userPlus, size: 18, color: Color(0xFF059669)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Add New Customer',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Create profile and assign to current order',
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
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
                        decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(15)),
                        child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Already Registered Customers Box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ALREADY REGISTERED CUSTOMERS (${widget.existingCustomers.length})',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF475569), letterSpacing: 0.4),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<PosRegisteredCustomer>(
                            value: _chosenExisting,
                            isExpanded: true,
                            hint: const Text(
                              '-- Choose from already added customers --',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                            ),
                            items: widget.existingCustomers.map((c) {
                              return DropdownMenuItem(
                                value: c,
                                child: Text('${c.name} (${c.custCode})', style: const TextStyle(fontSize: 12.5)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() => _chosenExisting = val);
                              if (val != null) {
                                widget.onSelectExisting(val);
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],

                const Text('CUSTOMER NAME *', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                _inputField(_nameCtrl, 'e.g. John Doe / Acme Corp'),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('PHONE NUMBER', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                          const SizedBox(height: 6),
                          _inputField(_phoneCtrl, '9876543210', isNumeric: true),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('EMAIL ADDRESS (@BNXMAIL.COM)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                          const SizedBox(height: 6),
                          _inputField(_emailCtrl, 'customer@bnxmail.com'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                const Text('GSTIN (OPTIONAL)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                _inputField(_gstinCtrl, '27AAAAA0000A1Z5'),
                const SizedBox(height: 12),

                const Text('BILLING ADDRESS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: TextField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
                    decoration: const InputDecoration(
                      hintText: 'Street address, City, Pincode',
                      hintStyle: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF334155),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: _submit,
                          icon: const Icon(LucideIcons.userPlus, size: 15),
                          label: const Text('Register & Assign', style: TextStyle(fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputField(TextEditingController ctrl, String hint, {bool isNumeric = false}) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: ctrl,
        keyboardType: isNumeric ? TextInputType.phone : TextInputType.text,
        style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: InputBorder.none,
          isDense: true,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// IMAGE 2: POS BARCODE HISTORY MODAL
// ═══════════════════════════════════════════════════════════════

class PosBarcodeHistoryDialog extends StatefulWidget {
  final List<PosOrderRecord> orders;
  final ValueChanged<PosOrderRecord> onShowBill;

  const PosBarcodeHistoryDialog({
    super.key,
    required this.orders,
    required this.onShowBill,
  });

  @override
  State<PosBarcodeHistoryDialog> createState() =>
      _PosBarcodeHistoryDialogState();
}

class _PosBarcodeHistoryDialogState extends State<PosBarcodeHistoryDialog> {
  final _searchCtrl = TextEditingController();
  String _paymentFilter = 'All Payments';
  bool _onlyToday = false;
  DateTime? _selectedDate;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PosOrderRecord> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    final now = DateTime.now();
    return widget.orders.where((o) {
      if (_onlyToday) {
        final d = o.createdAt;
        if (d.year != now.year || d.month != now.month || d.day != now.day) {
          return false;
        }
      } else if (_selectedDate != null) {
        final d = o.createdAt;
        if (d.year != _selectedDate!.year ||
            d.month != _selectedDate!.month ||
            d.day != _selectedDate!.day) {
          return false;
        }
      }
      if (_paymentFilter != 'All Payments' &&
          o.paymentMode.toUpperCase() != _paymentFilter.toUpperCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return o.billNo.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayOrders = widget.orders.where((o) =>
        o.createdAt.year == now.year &&
        o.createdAt.month == now.month &&
        o.createdAt.day == now.day);
    final todayTotal =
        todayOrders.fold<double>(0, (sum, o) => sum + o.totalAmount);
    final list = _filtered;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Center(
        child: Container(
          width: 740,
          constraints: BoxConstraints(
            maxWidth: 760,
            maxHeight: MediaQuery.of(context).size.height * 0.86,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 18, 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Icon(LucideIcons.history, size: 18, color: Color(0xFF0F172A)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'POS Barcode History',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Recent transactions and scanned items',
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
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
                        decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(15)),
                        child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(fontSize: 12.5),
                              decoration: const InputDecoration(
                                hintText: 'Search Invoice or Client...',
                                hintStyle: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                                prefixIcon: Icon(LucideIcons.search, size: 15, color: Color(0xFF94A3B8)),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(vertical: 9),
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () => setState(() {
                            _onlyToday = !_onlyToday;
                            if (_onlyToday) _selectedDate = null;
                          }),
                          icon: const Icon(LucideIcons.calendar, size: 14),
                          label: const Text('Today', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _onlyToday ? const Color(0xFFECFDF5) : Colors.white,
                            foregroundColor: _onlyToday ? const Color(0xFF059669) : const Color(0xFF0F172A),
                            side: BorderSide(color: _onlyToday ? const Color(0xFF10B981) : const Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setState(() {
                                _selectedDate = picked;
                                _onlyToday = false;
                              });
                            } else if (_selectedDate != null) {
                              setState(() => _selectedDate = null);
                            }
                          },
                          icon: const Icon(LucideIcons.calendarDays, size: 14),
                          label: Text(
                            _selectedDate == null
                                ? 'dd/mm/yyyy'
                                : '${_selectedDate!.day.toString().padLeft(2, '0')}/${_selectedDate!.month.toString().padLeft(2, '0')}/${_selectedDate!.year}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _selectedDate != null ? const Color(0xFFECFDF5) : Colors.white,
                            foregroundColor: _selectedDate != null ? const Color(0xFF059669) : const Color(0xFF475569),
                            side: BorderSide(color: _selectedDate != null ? const Color(0xFF10B981) : const Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _paymentFilter,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
                              items: const ['All Payments', 'CASH', 'UPI', 'CARD', 'CREDIT']
                                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _paymentFilter = v);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(LucideIcons.clock, size: 13, color: Color(0xFF10B981)),
                            const SizedBox(width: 6),
                            Text(
                              "Today's Snapshot: ${todayOrders.length} orders (₹${formatPosInr(todayTotal)} sales)",
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569), fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () => setState(() => _onlyToday = true),
                          child: const Text(
                            'Filter Today →',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF059669)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Expanded(
                child: list.isEmpty
                    ? const Center(
                        child: Text(
                          'No matching transactions found.',
                          style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(22, 4, 22, 20),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, idx) {
                          final o = list[idx];
                          final d = o.createdAt;
                          final dtStr =
                              '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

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
                                Row(
                                  children: [
                                    Text(o.billNo, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(4)),
                                      child: Text(o.status, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF16A34A))),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(4)),
                                      child: Text(o.paymentMode.toUpperCase(), style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                                    ),
                                    const Spacer(),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text('₹${formatPosInr(o.totalAmount)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                        Text('${o.items.length} items', style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                                      ],
                                    ),
                                    const SizedBox(width: 12),
                                    OutlinedButton.icon(
                                      onPressed: () => widget.onShowBill(o),
                                      icon: const Icon(LucideIcons.receiptText, size: 13, color: Color(0xFF059669)),
                                      label: const Text('Show Bill', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(color: Color(0xFFA7F3D0)),
                                        backgroundColor: const Color(0xFFECFDF5),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$dtStr  ·  ${o.customerName}  ·  Billed by: ${o.billedBy}',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: const [
                                          Expanded(flex: 5, child: Text('ITEM', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8)))),
                                          Expanded(flex: 2, child: Text('QTY', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8)))),
                                          Expanded(flex: 2, child: Text('PRICE', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8)))),
                                          Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: Text('TOTAL', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8))))),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ...o.items.map((it) => Padding(
                                            padding: const EdgeInsets.only(bottom: 4),
                                            child: Row(
                                              children: [
                                                Expanded(flex: 5, child: Text(it.name, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)))),
                                                Expanded(flex: 2, child: Text('${it.qty} ${it.unit}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)))),
                                                Expanded(flex: 2, child: Text('₹${formatPosInr(it.price)}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)))),
                                                Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: Text('₹${formatPosInr(it.total)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))))),
                                              ],
                                            ),
                                          )),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// IMAGE 3: PAYMENT SUCCESSFUL! THERMAL RECEIPT MODAL
// ═══════════════════════════════════════════════════════════════

class PosThermalReceiptDialog extends StatefulWidget {
  final PosOrderRecord order;
  final String showroomName;
  final String showroomAddress;
  final String businessEmail;
  final String gstin;
  final VoidCallback onNewOrder;

  const PosThermalReceiptDialog({
    super.key,
    required this.order,
    required this.showroomName,
    required this.showroomAddress,
    required this.businessEmail,
    required this.gstin,
    required this.onNewOrder,
  });

  @override
  State<PosThermalReceiptDialog> createState() =>
      _PosThermalReceiptDialogState();
}

class _PosThermalReceiptDialogState extends State<PosThermalReceiptDialog> {
  String _printerSize = '2" (58mm)';
  bool _includeGst = true;
  bool _includeLoyalty = true;
  bool _creditOption = false;
  late final TextEditingController _gstCtrl;

  @override
  void initState() {
    super.initState();
    _gstCtrl = TextEditingController(
      text: widget.order.gstAmount.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _gstCtrl.dispose();
    super.dispose();
  }

  double get _liveGst => _includeGst ? (double.tryParse(_gstCtrl.text.trim()) ?? widget.order.gstAmount) : 0;
  double get _liveTotal => widget.order.subtotal + _liveGst;
  double get _roundOff => _liveTotal.roundToDouble() - _liveTotal;

  @override
  Widget build(BuildContext context) {
    final d = widget.order.createdAt;
    final dateStr = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    final timeStr = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Container(
          width: 390,
          constraints: BoxConstraints(
            maxWidth: 410,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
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
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Emerald Green Top Banner (Image 3)
              Container(
                width: double.infinity,
                color: const Color(0xFF059669),
                padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(LucideIcons.check, color: Colors.white, size: 20),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Payment Successful!',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Order ${widget.order.billNo} generated',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFFD1FAE5)),
                        ),
                      ],
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF0F172A)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Printer Size:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: ['2" (58mm)', '3" (80mm)', '4" (100mm)'].map((size) {
                          final active = _printerSize == size;
                          return InkWell(
                            onTap: () => setState(() => _printerSize = size),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: active ? const Color(0xFF059669) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                size == '2" (58mm)' ? '2" (58mm) ★ Rec' : size,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: active ? Colors.white : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Text(
                          'Recommended: $_printerSize Mini for compact ${widget.order.items.length}-item quick receipt',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          _checkChip('Product GST', _includeGst, (v) => setState(() => _includeGst = v)),
                          _checkChip('Loyalty Points', _includeLoyalty, (v) => setState(() => _includeLoyalty = v)),
                          _checkChip('Credit Option', _creditOption, (v) => setState(() => _creditOption = v)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text('Bill Total GST:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          SizedBox(
                            width: 110,
                            height: 34,
                            child: TextField(
                              controller: _gstCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType: TextInputType.number,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              decoration: InputDecoration(
                                prefixText: '₹ ',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('(Live updates receipt)', style: TextStyle(fontSize: 10.5, color: Color(0xFF059669), fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Thermal Receipt Preview
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAFAFA),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(widget.showroomName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.4)),
                            const SizedBox(height: 2),
                            Text(widget.showroomAddress, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9.5, color: Color(0xFF475569))),
                            Text(widget.businessEmail, style: const TextStyle(fontSize: 9.5, color: Color(0xFF0F172A))),
                            Text('GST: ${widget.gstin}', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold)),
                            Text('Receipt No: ${widget.order.billNo}', style: const TextStyle(fontSize: 9.5, color: Color(0xFF334155))),
                            const Divider(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Date: $dateStr', style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace')),
                                Text('Time: $timeStr', style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace')),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Customer: ${widget.order.customerName}', style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace')),
                                Text('Mode: ${widget.order.paymentMode.toUpperCase()}', style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace')),
                              ],
                            ),
                            const Divider(height: 14),
                            Row(
                              children: const [
                                Expanded(flex: 4, child: Text('ITEM', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'monospace'))),
                                Expanded(flex: 2, child: Text('QTY', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'monospace'))),
                                Expanded(flex: 2, child: Text('RATE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'monospace'))),
                                Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: Text('AMOUNT', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'monospace')))),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ...widget.order.items.map((it) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    children: [
                                      Expanded(flex: 4, child: Text(it.name, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, fontFamily: 'monospace'))),
                                      Expanded(flex: 2, child: Text('${it.qty} ${it.unit}', style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace'))),
                                      Expanded(flex: 2, child: Text('₹${formatPosInr(it.price)}', style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace'))),
                                      Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: Text('₹${formatPosInr(it.total)}', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, fontFamily: 'monospace')))),
                                    ],
                                  ),
                                )),
                            const Divider(height: 14),
                            _receiptRow('SUBTOTAL:', '₹${formatPosInr(widget.order.subtotal)}'),
                            _receiptRow('GST:', '₹${_liveGst.toStringAsFixed(2)}'),
                            _receiptRow('ROUND OFF:', '${_roundOff >= 0 ? '+' : ''}₹${_roundOff.toStringAsFixed(2)}'),
                            const Divider(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('GRAND TOTAL:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                                Text('₹${formatPosInr(_liveTotal.round())}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Printing $_printerSize receipt for ${widget.order.billNo}...'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          icon: const Icon(LucideIcons.printer, size: 15),
                          label: const Text('Print', style: TextStyle(fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onNewOrder();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('New Order', style: TextStyle(fontWeight: FontWeight.bold)),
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

  Widget _checkChip(String label, bool val, ValueChanged<bool> onChanged) {
    return InkWell(
      onTap: () => onChanged(!val),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: val,
              onChanged: (v) => onChanged(v ?? false),
              activeColor: const Color(0xFF059669),
            ),
          ),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
        ],
      ),
    );
  }

  Widget _receiptRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace', color: Color(0xFF475569))),
          Text(val, style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace', fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
