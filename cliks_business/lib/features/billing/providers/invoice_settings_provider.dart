import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/account_provider.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../sales_invoice/providers/sales_invoice_state_provider.dart';
import '../sales_invoice/services/sales_invoice_api_service.dart';

class InvoiceSettingsState {
  final List<String> invoiceTypes;
  final List<String> invoiceStatuses;
  final List<String> paymentModes;
  final List<String> termsList;
  final List<String> unitsList;
  final List<String> gstRates;
  final List<String> discountTypes;

  InvoiceSettingsState({
    required this.invoiceTypes,
    required this.invoiceStatuses,
    required this.paymentModes,
    required this.termsList,
    required this.unitsList,
    required this.gstRates,
    required this.discountTypes,
  });

  factory InvoiceSettingsState.defaults() => InvoiceSettingsState(
        invoiceTypes: ['GST', 'Non-GST', 'Quotation', 'Proforma Invoice'],
        invoiceStatuses: ['Draft', 'Unpaid', 'Paid', 'Overdue'],
        paymentModes: ['Cash', 'UPI', 'Bank', 'Credit'],
        termsList: [
          'Due on Receipt',
          'Net 15 Days',
          'Net 30 Days',
          'Net 60 Days',
        ],
        unitsList: ['Pcs', 'Kg', 'Mtr', 'Box', 'Nos'],
        gstRates: ['0%', '5%', '12%', '18%', '28%'],
        discountTypes: ['Percentage', 'Flat Amount'],
      );

  factory InvoiceSettingsState.fromApiMap(Map<String, dynamic> raw) {
    final defaults = InvoiceSettingsState.defaults();
    final config = raw['configuration'] is Map
        ? Map<String, dynamic>.from(raw['configuration'] as Map)
        : raw;
    final nested = config['invoice_settings'] is Map
        ? Map<String, dynamic>.from(config['invoice_settings'] as Map)
        : (config['invoiceSettings'] is Map
            ? Map<String, dynamic>.from(config['invoiceSettings'] as Map)
            : config);

    List<String> parseList(List<String> keys, List<String> fallback) {
      for (final key in keys) {
        final val = nested[key] ?? config[key];
        if (val is List) {
          final parsed = val
              .map((e) => e?.toString().trim() ?? '')
              .where((e) => e.isNotEmpty)
              .toList();
          if (parsed.isNotEmpty) return parsed;
        }
      }
      return List<String>.from(fallback);
    }

    return InvoiceSettingsState(
      invoiceTypes: parseList(
        ['invoice_types', 'invoiceTypes'],
        defaults.invoiceTypes,
      ),
      invoiceStatuses: parseList(
        ['invoice_statuses', 'invoiceStatuses'],
        defaults.invoiceStatuses,
      ),
      paymentModes: parseList(
        ['payment_modes', 'paymentModes'],
        defaults.paymentModes,
      ),
      termsList: parseList(
        ['terms_list', 'termsList', 'terms'],
        defaults.termsList,
      ),
      unitsList: parseList(
        ['units_list', 'unitsList', 'units'],
        defaults.unitsList,
      ),
      gstRates: parseList(
        ['gst_rates', 'gstRates'],
        defaults.gstRates,
      ),
      discountTypes: parseList(
        ['discount_types', 'discountTypes'],
        defaults.discountTypes,
      ),
    );
  }

  Map<String, dynamic> toApiPayload() => {
        'invoice_settings': {
          'invoice_types': invoiceTypes,
          'invoice_statuses': invoiceStatuses,
          'payment_modes': paymentModes,
          'terms_list': termsList,
          'units_list': unitsList,
          'gst_rates': gstRates,
          'discount_types': discountTypes,
        },
        'invoice_types': invoiceTypes,
        'invoice_statuses': invoiceStatuses,
        'payment_modes': paymentModes,
        'terms_list': termsList,
        'units_list': unitsList,
        'gst_rates': gstRates,
        'discount_types': discountTypes,
      };

  InvoiceSettingsState copyWith({
    List<String>? invoiceTypes,
    List<String>? invoiceStatuses,
    List<String>? paymentModes,
    List<String>? termsList,
    List<String>? unitsList,
    List<String>? gstRates,
    List<String>? discountTypes,
  }) {
    return InvoiceSettingsState(
      invoiceTypes: invoiceTypes ?? List.from(this.invoiceTypes),
      invoiceStatuses: invoiceStatuses ?? List.from(this.invoiceStatuses),
      paymentModes: paymentModes ?? List.from(this.paymentModes),
      termsList: termsList ?? List.from(this.termsList),
      unitsList: unitsList ?? List.from(this.unitsList),
      gstRates: gstRates ?? List.from(this.gstRates),
      discountTypes: discountTypes ?? List.from(this.discountTypes),
    );
  }
}

class InvoiceSettingsNotifier extends StateNotifier<InvoiceSettingsState> {
  final Ref _ref;
  String? _loadedScope;

  InvoiceSettingsNotifier(this._ref) : super(InvoiceSettingsState.defaults());

  (String, String?) _currentScope() {
    final email = _ref.read(activeAccountProvider).email.trim().toLowerCase();
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    return (email, branchId);
  }

  void updateSettings(InvoiceSettingsState newState) {
    state = newState;
  }

  Future<void> loadFromApi({bool force = false}) async {
    final (email, branchId) = _currentScope();
    final scopeKey = '$email|${branchId ?? 'all'}';
    if (!force && _loadedScope == scopeKey) return;

    try {
      final repo = _ref.read(salesInvoiceRepositoryProvider);
      final data = await repo.fetchInvoiceSettings(
        accountEmail: email.isEmpty ? null : email,
        branchId: branchId,
      );
      if (!mounted) return;
      _loadedScope = scopeKey;
      if (data != null) {
        state = InvoiceSettingsState.fromApiMap(data);
      } else {
        state = InvoiceSettingsState.defaults();
      }
    } catch (_) {
      // Keep current/default settings if offline or unauthenticated
    }
  }

  Future<void> saveToApi(InvoiceSettingsState newState) async {
    final previous = state;
    state = newState;
    final (email, branchId) = _currentScope();
    try {
      final repo = _ref.read(salesInvoiceRepositoryProvider);
      await repo.saveInvoiceSettings(
        payload: newState.toApiPayload(),
        accountEmail: email.isEmpty ? null : email,
        branchId: branchId,
      );
      _loadedScope = '$email|${branchId ?? 'all'}';
    } catch (e) {
      if (mounted) {
        state = previous;
      }
      rethrow;
    }
  }
}

final invoiceSettingsProvider =
    StateNotifierProvider<InvoiceSettingsNotifier, InvoiceSettingsState>((ref) {
  return InvoiceSettingsNotifier(ref);
});
