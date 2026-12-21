import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/sales_invoice_models.dart';
import '../providers/sales_invoice_state_provider.dart';
import '../services/sales_invoice_api_service.dart';

class CreateSalesReturnDialog extends ConsumerStatefulWidget {
  const CreateSalesReturnDialog({
    super.key,
    this.kind = SalesReturnKind.sales,
    this.onClose,
  });

  final SalesReturnKind kind;
  final VoidCallback? onClose;

  static Future<void> show(
    BuildContext context, {
    SalesReturnKind kind = SalesReturnKind.sales,
  }) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => CreateSalesReturnDialog(kind: kind),
  );

  @override
  ConsumerState<CreateSalesReturnDialog> createState() =>
      _CreateSalesReturnDialogState();
}

class _CreateSalesReturnDialogState
    extends ConsumerState<CreateSalesReturnDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _serial = TextEditingController();
  final _period = TextEditingController();
  final _amount = TextEditingController();
  final _quantities = <int, TextEditingController>{};
  late final (String, String?) _scope;
  SalesInvoiceModel? _invoice;
  int? _coveredItem;
  bool _saving = false;
  bool _manualAmount = false;
  String? _error;

  bool get _warranty => widget.kind == SalesReturnKind.warranty;

  @override
  void initState() {
    super.initState();
    final state = ref.read(salesInvoiceStateProvider);
    _scope = (state.accountKey, state.branchId);
    if (_warranty) {
      Future.microtask(() {
        if (mounted) {
          ref.read(salesInvoiceStateProvider.notifier).ensureCatalogsLoaded();
        }
      });
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _reason,
      _serial,
      _period,
      _amount,
      ..._quantities.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _close() {
    final close = widget.onClose;
    if (close == null) {
      Navigator.of(context).pop();
    } else {
      close();
    }
  }

  void _selectInvoice(SalesInvoiceModel? invoice) {
    setState(() {
      _invoice = invoice;
      _coveredItem = null;
      _error = null;
      _serial.clear();
      _period.clear();
      _amount.clear();
      _manualAmount = false;
      for (final controller in _quantities.values) {
        controller.dispose();
      }
      _quantities.clear();
    });
  }

  String _warrantyPeriod(SalesInvoiceItemModel line, SalesInvoiceState state) {
    if (line.warrantyPeriod.isNotEmpty) return line.warrantyPeriod;
    return state.products
            .where((product) => product.id == line.productId)
            .firstOrNull
            ?.warrantyPeriod ??
        '';
  }

  void _selectCoveredItem(int? index, SalesInvoiceState state) {
    if (index == null) return;
    final line = _invoice!.items[index];
    setState(() {
      for (final controller in _quantities.values) {
        controller.dispose();
      }
      _quantities
        ..clear()
        ..[index] = TextEditingController(text: _initialQuantity(line.qty));
      _coveredItem = index;
      _manualAmount = false;
      _serial.text = line.serialNumber;
      _period.text = _warrantyPeriod(line, state);
      _amount.text = _lineTotal(line, _quantity(index)).toStringAsFixed(2);
    });
  }

  String _initialQuantity(double invoiced) =>
      invoiced < 1 ? invoiced.toString() : '1';

  double _quantity(int index) =>
      double.tryParse(_quantities[index]?.text.trim() ?? '') ?? 0;

  double _lineTotal(SalesInvoiceItemModel line, double quantity) =>
      line.qty > 0 ? line.total * quantity / line.qty : 0;

  double get _salesTotal {
    final invoice = _invoice;
    if (invoice == null) return 0;
    return _quantities.keys.fold(
      0.0,
      (sum, index) => sum + _lineTotal(invoice.items[index], _quantity(index)),
    );
  }

  Future<void> _submit() async {
    if (_saving) return;
    final invoice = _invoice;
    if (invoice == null || _quantities.isEmpty) {
      setState(
        () => _error = 'Select an invoice and at least one returned item.',
      );
      return;
    }
    final state = ref.read(salesInvoiceStateProvider);
    if (_scope != (state.accountKey, state.branchId)) {
      setState(
        () =>
            _error = 'The active account or branch changed. Reopen this form.',
      );
      return;
    }
    if (!_form.currentState!.validate()) return;
    final amount = _warranty ? double.parse(_amount.text.trim()) : _salesTotal;
    final entries = _quantities.keys.map((index) {
      final line = invoice.items[index];
      final quantity = _quantity(index);
      return SalesReturnItemModel(
        productId: line.productId,
        name: line.name,
        qty: quantity,
        rate: line.rate,
        gstRate: line.gstRate,
        total: _lineTotal(line, quantity),
        serialNumber: _warranty ? _serial.text.trim() : line.serialNumber,
        warrantyPeriod: _warranty ? _period.text.trim() : '',
      );
    }).toList();
    if (!amount.isFinite ||
        amount < 0 ||
        (!_warranty && amount > invoice.grandTotal + 0.01)) {
      setState(
        () => _error = 'Enter a valid return amount within the allowed total.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final record = await ref
          .read(salesInvoiceStateProvider.notifier)
          .createSalesReturn(
            kind: widget.kind,
            invoiceId: invoice.id,
            invoiceNumber: invoice.invoiceNumber,
            customerId: invoice.customerId ?? '',
            customerName: invoice.customerName,
            returnDate: DateTime.now().toUtc().toIso8601String(),
            reason: _reason.text.trim(),
            totalAmount: amount,
            items: entries,
          );
      if (!mounted) return;
      final current = ref.read(salesInvoiceStateProvider);
      if (_scope != (current.accountKey, current.branchId)) {
        setState(() => _saving = false);
        _close();
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      _close();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${_warranty ? 'Warranty claim' : 'Sales return'} ${record.returnNumber} saved.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is SalesInvoiceApiException
            ? error.message
            : error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesInvoiceStateProvider);
    final scopeChanged = _scope != (state.accountKey, state.branchId);
    final invoices = state.invoices
        .where(
          (invoice) =>
              !invoice.isCancelled &&
              invoice.invoiceNumber.isNotEmpty &&
              invoice.customerName.isNotEmpty,
        )
        .toList();
    final invoice = _invoice;
    final items = invoice?.items ?? const <SalesInvoiceItemModel>[];

    return PopScope(
      canPop: !_saving,
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _warranty
                              ? 'Log Warranty Claim'
                              : 'Create Sales Return',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: _saving ? null : _close,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  if (scopeChanged)
                    const Text(
                      'The active account or branch changed. Reopen this form.',
                    )
                  else if (state.isLoadingInvoices && invoices.isEmpty)
                    const LinearProgressIndicator()
                  else if (invoices.isEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.invoicesError ??
                              'No eligible sales invoices were found.',
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(salesInvoiceStateProvider.notifier)
                              .loadInvoices(force: true),
                          child: const Text('Reload invoices'),
                        ),
                      ],
                    )
                  else ...[
                    DropdownButtonFormField<SalesInvoiceModel>(
                      value: invoices.contains(invoice) ? invoice : null,
                      decoration: const InputDecoration(
                        labelText: 'Original invoice / customer',
                      ),
                      isExpanded: true,
                      items: [
                        for (final record in invoices)
                          DropdownMenuItem(
                            value: record,
                            child: Text(
                              '${record.invoiceNumber} — ${record.customerName}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _saving ? null : _selectInvoice,
                    ),
                    if (invoice != null && items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Cliks returned no line items for this invoice.',
                        ),
                      ),
                    if (items.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      if (_warranty)
                        DropdownButtonFormField<int>(
                          key: ValueKey(invoice),
                          value: _coveredItem,
                          decoration: const InputDecoration(
                            labelText: 'Covered product',
                          ),
                          isExpanded: true,
                          items: [
                            for (final (index, line) in items.indexed)
                              if (line.qty > 0)
                                DropdownMenuItem(
                                  value: index,
                                  child: Text(
                                    line.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                          ],
                          onChanged: _saving
                              ? null
                              : (index) => _selectCoveredItem(index, state),
                        )
                      else
                        ...items.indexed.map(
                          (entry) => CheckboxListTile(
                            key: ValueKey(('returned-line', entry.$1)),
                            contentPadding: EdgeInsets.zero,
                            title: Text(entry.$2.name),
                            subtitle: Text(
                              '${entry.$2.qty} invoiced · ${formatIndianCurrency(entry.$2.rate)} each',
                            ),
                            value: _quantities.containsKey(entry.$1),
                            onChanged: _saving || entry.$2.qty <= 0
                                ? null
                                : (selected) {
                                    setState(() {
                                      if (selected == true) {
                                        _quantities[entry
                                            .$1] = TextEditingController(
                                          text: _initialQuantity(entry.$2.qty),
                                        );
                                      } else {
                                        _quantities.remove(entry.$1)?.dispose();
                                      }
                                    });
                                  },
                          ),
                        ),
                      for (final index in _quantities.keys)
                        TextFormField(
                          key: ValueKey((invoice, index)),
                          controller: _quantities[index],
                          enabled: !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Return quantity · ${items[index].name}',
                          ),
                          onChanged: (_) {
                            if (!_warranty) {
                              setState(() {});
                            } else if (!_manualAmount) {
                              _amount.text = _lineTotal(
                                items[index],
                                _quantity(index),
                              ).toStringAsFixed(2);
                            }
                          },
                          validator: (value) {
                            final qty = double.tryParse(value?.trim() ?? '');
                            return qty == null ||
                                    !qty.isFinite ||
                                    qty <= 0 ||
                                    qty > items[index].qty
                                ? 'Enter a quantity above zero and within ${items[index].qty}.'
                                : null;
                          },
                        ),
                      if (_warranty && _coveredItem != null) ...[
                        TextFormField(
                          controller: _serial,
                          enabled: !_saving,
                          decoration: const InputDecoration(
                            labelText: 'Serial / IMEI number',
                          ),
                        ),
                        TextFormField(
                          controller: _period,
                          enabled: !_saving,
                          decoration: const InputDecoration(
                            labelText: 'Warranty period',
                          ),
                        ),
                        TextFormField(
                          controller: _amount,
                          enabled: !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Return amount (₹)',
                          ),
                          onChanged: (_) => _manualAmount = true,
                          validator: (value) {
                            final amount = double.tryParse(value?.trim() ?? '');
                            return amount == null ||
                                    !amount.isFinite ||
                                    amount < 0
                                ? 'Enter a non-negative return amount.'
                                : null;
                          },
                        ),
                      ],
                      TextFormField(
                        controller: _reason,
                        enabled: !_saving,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Reason / notes',
                        ),
                      ),
                      if (!_warranty) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Credit note total  ${formatIndianCurrency(_salesTotal)}',
                        ),
                      ],
                    ],
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed:
                        _saving ||
                            scopeChanged ||
                            state.isSubmitting ||
                            !invoices.contains(invoice) ||
                            _quantities.isEmpty
                        ? null
                        : _submit,
                    child: Text(_saving ? 'Saving…' : 'Submit & Save Record'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
