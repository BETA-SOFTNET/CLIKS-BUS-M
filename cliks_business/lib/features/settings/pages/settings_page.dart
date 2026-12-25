import '../../subscription/widgets/subscription_access_ui.dart';
import '../../subscription/models/subscription_limits.dart';
import '../../subscription/providers/subscription_provider.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/network/cliks_auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../data/account_provider.dart';
import '../../billing/loyalty/providers/loyalty_state_provider.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../data/business_settings_repository.dart';
import '../widgets/fin_pro_settings_tab.dart';
import '../widgets/settings_form_widgets.dart';
import '../../billing/audit_center/providers/ca_state_provider.dart';
import '../../billing/inventory_products/widgets/product_bulk_import_dialog.dart';
import '../../../widgets/app_ui_kit.dart';
import '../../../widgets/bento/bento.dart';

final businessSettingsRepositoryProvider = Provider.autoDispose
    .family<BusinessSettingsRepository, (String, String)>((ref, scope) {
      return BusinessSettingsRepository(
        accountEmail: scope.$1,
        branchId: scope.$2,
      );
    });

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(
      activeAccountProvider.select((account) => account.email),
    );
    final branch = ref.watch(selectedShowroomScopeProvider);
    return _SettingsEditor(
      key: ValueKey((email, branch)),
      repository: ref.watch(
        businessSettingsRepositoryProvider((email, branch)),
      ),
    );
  }
}

class _SettingsEditor extends ConsumerStatefulWidget {
  const _SettingsEditor({super.key, required this.repository});

  final BusinessSettingsRepository repository;

  @override
  ConsumerState<_SettingsEditor> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<_SettingsEditor>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Print Tab State
  String? _printerType;
  bool? _repeatHeader;
  final TextEditingController _displayTitleController = TextEditingController();
  String? _pageDim;

  // Taxes & GST State
  bool? _enableGstMode;
  bool? _forceHsnMandatory;
  bool? _applyReverseCharge;
  bool? _showPlaceOfSupply;

  // Contacts State
  bool? _contactGroupClustering;
  bool? _activeStatusBadging;
  bool? _autoReminders;

  // Accounting State
  bool? _enableAccountingModule;

  // Payment State
  bool? _instantUpiQr;
  bool? _cardPaymentSettlements;
  bool? _automatedReminders;

  // Transaction Tab State
  bool? _invoiceBillNo;
  bool? _addTimeOnTransactions;
  bool? _cashSaleByDefault;
  bool? _billingNameOfContacts;
  bool? _customersPoDetails;

  // Items Table State
  bool? _inclusiveTaxOnRate;
  bool? _displayPurchasePrice;
  bool? _showLast5SalePrice;
  bool? _showLast5PurchasePrice;
  bool? _freeItemQty;
  bool? _count;

  // Taxes, Discount & Totals State
  bool? _transactionWiseTax;
  bool? _transactionWiseDiscount;
  bool? _roundOffTotal;

  // More Transaction Features State
  bool? _ewayBillNo;
  bool? _quickEntry;
  bool? _doNotShowPreview;
  bool? _passcodeForEditDelete;
  bool? _discountDuringPayments;
  bool? _linkPaymentsToInvoices;
  bool? _dueDatesTerms;
  bool? _showProfitOnSale;

  // Transaction Prefixes Controllers
  final TextEditingController _salePrefixController = TextEditingController();
  final TextEditingController _creditNotePrefixController =
      TextEditingController();
  final TextEditingController _saleOrderPrefixController =
      TextEditingController();
  final TextEditingController _purchaseOrderPrefixController =
      TextEditingController();
  final TextEditingController _estimatePrefixController =
      TextEditingController();
  final TextEditingController _proformaPrefixController =
      TextEditingController();
  final TextEditingController _deliveryChallanPrefixController =
      TextEditingController();
  final TextEditingController _paymentInPrefixController =
      TextEditingController();

  // Billing Type
  String? _billingType;
  bool? _allowCreditSales;
  bool? _showProductPictures;
  bool? _kioskMode;

  // General Tab State
  bool? _securityPasscode;
  bool? _preventNegativeInventory;
  bool? _lockContactGeneration;
  bool? _godownLinks;
  bool? _autoBackup;
  bool? _auditTrail;
  bool? _activateDeliveryChallans;
  bool? _reverseGoodsLogic;
  bool? _displayAmount;
  bool? _darkMode;
  String? _language;
  bool? _pushNotifications;
  bool? _emailDigest;
  bool? _publicProfile;
  bool? _twoFactorAuth;
  bool? _dataAnalytics;

  // Customization & Loyalty State (Image 1, 2, 3)
  bool _showCustomization = false;
  bool? _enableLoyaltyPoints;
  final TextEditingController _spendRequiredController =
      TextEditingController();
  final TextEditingController _pointValueController = TextEditingController();
  final TextEditingController _maxClaimPercentageController =
      TextEditingController();

  // Org Profile State
  final TextEditingController _businessNameController = TextEditingController();
  final TextEditingController _phoneNumberController = TextEditingController();
  final TextEditingController _gstinController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _booksDateController = TextEditingController();
  final TextEditingController _pincodeController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  String? _businessVertical;
  String? _businessCategory;
  String? _stateRegistered;
  String? _logoPath;
  String? _signaturePath;
  bool _isSaving = false;

  bool? _betaClubApplied;
  Map<String, dynamic>? _baseline;
  String? _loadError;
  // Keep attempted edits in the next save if one of the endpoints failed.
  final _pendingFields = <String>{};

  static const _prefixFields = {
    'invoicePrefix', 'prefixPurchase', 'prefixCredit', 'prefixSaleOrder',
    'prefixEstimate', 'prefixChallan', 'prefixProforma', 'prefixPaymentIn',
  };

  static const _loyaltyNumbers = {
    'loyaltyRsPer1Point',
    'pointValueCurrency',
    'loyaltyMaxClaimPercent',
  };
  static const _languages = {
    'EN-US': 'English',
    'HI-IN': 'Hindi',
    'TA-IN': 'Tamil',
    'TE-IN': 'Telugu',
    'MR-IN': 'Marathi',
    'GU-IN': 'Gujarati',
  };
  static const _thermalPaperSizes = {
    '58mm': '2 Inch (Thermal)',
    '80mm': '3 Inch (Thermal)',
    '100mm': '4 Inch (Thermal)',
  };
  static final _paperSizes = [
    'A4 Size',
    'Letter',
    'Legal',
    ..._thermalPaperSizes.values,
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 11, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(caStateProvider.notifier).fetchIcaiVerification();
      }
    });
  }

  Future<void> _loadSettings() async {
    try {
      final data = await widget.repository.load();
      if (!mounted) return;
      _applySettingsData(data);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = _errorMessage(error));
    }
  }

  String _errorMessage(Object error) => switch (error) {
    CliksAuthException(:final message) => message,
    FormatException(:final message) => message,
    StateError(:final message) => message,
    _ => error.toString(),
  };

  Future<void> _saveSettings({required String successMessage}) async {
    final baseline = _baseline;
    if (baseline == null || _isSaving) return;
    FocusScope.of(context).unfocus();
    try {
      final changes = <String, dynamic>{
        for (final field in _formValues().entries)
          if (baseline[field.key] != field.value ||
              _pendingFields.contains(field.key))
            field.key: field.value,
      };
      if (changes.isEmpty) {
        AppSnackbar.show(context, 'No changes to save.', type: SnackType.info);
        return;
      }
      if (changes['companyName'] == '') {
        throw const FormatException('Enter a business name.');
      }
      if (changes['booksBeginDate'] case final String date
          when date.isNotEmpty) {
        final parsed = DateTime.tryParse(date);
        if (parsed == null ||
            parsed.toIso8601String().split('T').first != date) {
          throw const FormatException(
            'Enter the books beginning date as YYYY-MM-DD.',
          );
        }
      }
      for (final key in _loyaltyNumbers) {
        if (!changes.containsKey(key)) continue;
        final number = num.tryParse(changes[key] as String);
        if (number == null ||
            !number.isFinite ||
            number < 0 ||
            (key == 'loyaltyRsPer1Point' && number == 0) ||
            (key == 'loyaltyMaxClaimPercent' && number > 100)) {
          throw const FormatException(
            'Enter a positive spend per point, a non-negative point value, '
            'and a claim percentage from 0 to 100.',
          );
        }
        changes[key] = number;
      }

      final access = ref.read(subscriptionAccessProvider);
      setState(() => _isSaving = true);
      if (changes['kioskMode'] == true) {
        await access.requireTier(BusinessTier.growth, 'Kiosk mode');
      }
      if (changes['ewayBill'] == true) {
        await access.requireTier(BusinessTier.standard, 'E-way bill settings');
      }
      if (changes.keys.any(_isLoyaltyField)) {
        await access.requireTier(BusinessTier.standard, 'Loyalty points');
      }
      if (changes.keys.any(_prefixFields.contains)) {
        int configured(Map<String, dynamic> values) =>
            _prefixFields.where((key) => (values[key] as String?)?.isNotEmpty == true).length;
        final requested = configured(_formValues());
        final existing = configured(baseline);
        if (requested > 0 && requested >= existing) {
          await access.requireTier(
            requested <= 2 ? BusinessTier.standard
                : requested == 3 ? BusinessTier.growth : BusinessTier.elite,
            'Configuring $requested transaction prefixes',
          );
        }
      }
      if (!mounted) return;

      _pendingFields.addAll(changes.keys);
      if (changes['paperSize'] case final String paperSize) {
        for (final format in _thermalPaperSizes.entries) {
          if (format.value == paperSize) {
            changes.remove('paperSize');
            changes['thermalFormat'] = format.key;
            break;
          }
        }
      }

      final data = await widget.repository.save(changes);
      if (!mounted) return;
      _pendingFields.clear();
      _applySettingsData(data);
      if (changes.keys.any(_isLoyaltyField) &&
          ref.exists(loyaltyStateProvider)) {
        await ref.read(loyaltyStateProvider.notifier).loadSettings();
      }
      if (!mounted) return;
      AppSnackbar.show(context, successMessage, type: SnackType.success);
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
    } catch (error) {
      if (!mounted) return;
      AppSnackbar.show(context, _errorMessage(error), type: SnackType.error);
    } finally {
      if (mounted && _isSaving) setState(() => _isSaving = false);
    }
  }

  bool _isLoyaltyField(String field) =>
      field == 'loyaltyEnabled' || _loyaltyNumbers.contains(field);

  Map<String, dynamic> _formValues() => {
    'companyName': _businessNameController.text.trim(),
    'phone': _phoneNumberController.text.trim(),
    'gstinRef': _gstinController.text.trim(),
    'email': _emailController.text.trim(),
    'booksBeginDate': _booksDateController.text.trim(),
    'businessVerticalType': _businessVertical,
    'businessCategory': _businessCategory,
    'stateRegistered': _stateRegistered,
    'pincode': _pincodeController.text.trim(),
    'registeredAddress': _addressController.text.trim(),
    'logoUrl': _logoPath,
    'signatureUrl': _signaturePath,
    'passcode': _securityPasscode,
    'negativeStock': _preventNegativeInventory,
    'blockParties': _lockContactGeneration,
    'deliveryChallan': _activateDeliveryChallans,
    'godown': _godownLinks,
    'autoBackup': _autoBackup,
    'auditTrail': _auditTrail,
    'reverseGoodsLogic': _reverseGoodsLogic,
    'displayAmountChallan': _displayAmount,
    'invoiceBillNo': _invoiceBillNo,
    'addTime': _addTimeOnTransactions,
    'cashSale': _cashSaleByDefault,
    'billingName': _billingNameOfContacts,
    'customerPo': _customersPoDetails,
    'inclusiveTax': _inclusiveTaxOnRate,
    'displayPurchase': _displayPurchasePrice,
    'showLast5Sale': _showLast5SalePrice,
    'showLast5Purchase': _showLast5PurchasePrice,
    'freeQty': _freeItemQty,
    'countItems': _count,
    'txnTax': _transactionWiseTax,
    'txnDiscount': _transactionWiseDiscount,
    'roundOff': _roundOffTotal,
    'billingType': _billingType?.toLowerCase(),
    'allowCreditSales': _allowCreditSales,
    'showProductPictures': _showProductPictures,
    'kioskMode': _kioskMode,
    'invoicePrefix': _salePrefixController.text.trim(),
    'prefixPurchase': _purchaseOrderPrefixController.text.trim(),
    'prefixCredit': _creditNotePrefixController.text.trim(),
    'prefixSaleOrder': _saleOrderPrefixController.text.trim(),
    'prefixEstimate': _estimatePrefixController.text.trim(),
    'prefixChallan': _deliveryChallanPrefixController.text.trim(),
    'prefixProforma': _proformaPrefixController.text.trim(),
    'prefixPaymentIn': _paymentInPrefixController.text.trim(),
    'ewayBill': _ewayBillNo,
    'quickEntry': _quickEntry,
    'noInvoicePreview': _doNotShowPreview,
    'passcodeTxn': _passcodeForEditDelete,
    'discountPayments': _discountDuringPayments,
    'linkPayments': _linkPaymentsToInvoices,
    'dueDates': _dueDatesTerms,
    'showProfitSale': _showProfitOnSale,
    'printerType': _printerType?.toLowerCase(),
    'repeatHeader': _repeatHeader,
    'paperSize': _pageDim,
    'displayTitlePrint': _displayTitleController.text.trim(),
    'enableGst': _enableGstMode,
    'hsnCode': _forceHsnMandatory,
    'reverseCharge': _applyReverseCharge,
    'placeSupply': _showPlaceOfSupply,
    'partyGroup': _contactGroupClustering,
    'partyStatus': _activeStatusBadging,
    'loyaltyEnabled': _enableLoyaltyPoints,
    'payReminder': _autoReminders,
    'loyaltyRsPer1Point': _spendRequiredController.text.trim(),
    'pointValueCurrency': _pointValueController.text.trim(),
    'loyaltyMaxClaimPercent': _maxClaimPercentageController.text.trim(),
    'accountingModule': _enableAccountingModule,
    'paymentUpi': _instantUpiQr,
    'paymentCard': _cardPaymentSettlements,
    'paymentReminders': _automatedReminders,
    'darkMode': _darkMode,
    'language': _language,
    'notifications': _pushNotifications,
    'emailDigest': _emailDigest,
    'publicProfile': _publicProfile,
    'twoFactor': _twoFactorAuth,
    'dataSharing': _dataAnalytics,
    'betaClubApplied': _betaClubApplied,
  };

  bool? _readFlag(Object? value) => switch (value?.toString().toLowerCase()) {
    'true' || '1' => true,
    'false' || '0' => false,
    _ => null,
  };

  void _applySettingsData(Map<String, dynamic> data) {
    setState(() {
      _businessNameController.text = data['companyName']?.toString() ?? '';
      _phoneNumberController.text = data['phone']?.toString() ?? '';
      _gstinController.text = data['gstinRef']?.toString() ?? '';
      _emailController.text = data['email']?.toString() ?? '';
      _booksDateController.text =
          data['booksBeginDate']?.toString().split('T').first ?? '';
      _businessVertical = data['businessVerticalType']?.toString();
      _businessCategory = data['businessCategory']?.toString();
      _stateRegistered = data['stateRegistered']?.toString();
      _pincodeController.text = data['pincode']?.toString() ?? '';
      _addressController.text = data['registeredAddress']?.toString() ?? '';
      _logoPath = data['logoUrl']?.toString();
      _signaturePath = data['signatureUrl']?.toString();
      _securityPasscode = _readFlag(data['passcode']);
      _preventNegativeInventory = _readFlag(data['negativeStock']);
      _lockContactGeneration = _readFlag(data['blockParties']);
      _activateDeliveryChallans = _readFlag(data['deliveryChallan']);
      _godownLinks = _readFlag(data['godown']);
      _autoBackup = _readFlag(data['autoBackup']);
      _auditTrail = _readFlag(data['auditTrail']);
      _reverseGoodsLogic = _readFlag(data['reverseGoodsLogic']);
      _displayAmount = _readFlag(data['displayAmountChallan']);
      _invoiceBillNo = _readFlag(data['invoiceBillNo']);
      _addTimeOnTransactions = _readFlag(data['addTime']);
      _cashSaleByDefault = _readFlag(data['cashSale']);
      _billingNameOfContacts = _readFlag(data['billingName']);
      _customersPoDetails = _readFlag(data['customerPo']);
      _inclusiveTaxOnRate = _readFlag(data['inclusiveTax']);
      _displayPurchasePrice = _readFlag(data['displayPurchase']);
      _showLast5SalePrice = _readFlag(data['showLast5Sale']);
      _showLast5PurchasePrice = _readFlag(data['showLast5Purchase']);
      _freeItemQty = _readFlag(data['freeQty']);
      _count = _readFlag(data['countItems']);
      _transactionWiseTax = _readFlag(data['txnTax']);
      _transactionWiseDiscount = _readFlag(data['txnDiscount']);
      _roundOffTotal = _readFlag(data['roundOff']);
      final billingType = data['billingType']?.toString();
      _billingType = switch (billingType?.toLowerCase()) {
        'lite' => 'Lite',
        'full' => 'Full',
        _ => billingType,
      };
      _allowCreditSales = _readFlag(data['allowCreditSales']);
      _showProductPictures = _readFlag(data['showProductPictures']);
      _kioskMode = _readFlag(data['kioskMode']);
      _salePrefixController.text = data['invoicePrefix']?.toString() ?? '';
      _purchaseOrderPrefixController.text =
          data['prefixPurchase']?.toString() ?? '';
      _creditNotePrefixController.text = data['prefixCredit']?.toString() ?? '';
      _saleOrderPrefixController.text =
          data['prefixSaleOrder']?.toString() ?? '';
      _estimatePrefixController.text = data['prefixEstimate']?.toString() ?? '';
      _deliveryChallanPrefixController.text =
          data['prefixChallan']?.toString() ?? '';
      _proformaPrefixController.text = data['prefixProforma']?.toString() ?? '';
      _paymentInPrefixController.text =
          data['prefixPaymentIn']?.toString() ?? '';
      _ewayBillNo = _readFlag(data['ewayBill']);
      _quickEntry = _readFlag(data['quickEntry']);
      _doNotShowPreview = _readFlag(data['noInvoicePreview']);
      _passcodeForEditDelete = _readFlag(data['passcodeTxn']);
      _discountDuringPayments = _readFlag(data['discountPayments']);
      _linkPaymentsToInvoices = _readFlag(data['linkPayments']);
      _dueDatesTerms = _readFlag(data['dueDates']);
      _showProfitOnSale = _readFlag(data['showProfitSale']);
      _printerType = data['printerType']?.toString().toUpperCase();
      _repeatHeader = _readFlag(data['repeatHeader']);
      final thermalWidth = data['thermalFormat']?.toString().toLowerCase();
      final thermalSize = _thermalPaperSizes[thermalWidth];
      _pageDim = data['paperSize']?.toString();
      if (thermalSize != null && _printerType != 'REGULAR') {
        _printerType = 'THERMAL';
        _pageDim = thermalSize;
      }
      _displayTitleController.text =
          data['displayTitlePrint']?.toString() ?? '';
      _enableGstMode = _readFlag(data['enableGst']);
      _forceHsnMandatory = _readFlag(data['hsnCode']);
      _applyReverseCharge = _readFlag(data['reverseCharge']);
      _showPlaceOfSupply = _readFlag(data['placeSupply']);
      _contactGroupClustering = _readFlag(data['partyGroup']);
      _activeStatusBadging = _readFlag(data['partyStatus']);
      _enableLoyaltyPoints =
          _readFlag(data['loyaltyEnabled']) ?? _readFlag(data['loyalty']);
      _autoReminders = _readFlag(data['payReminder']);
      _spendRequiredController.text =
          data['loyaltyRsPer1Point']?.toString() ?? '';
      final legacyPoints = double.tryParse('${data['loyaltyPointsPer1Rs']}');
      final pointValue =
          data['pointValueCurrency'] ??
          (legacyPoints != null && legacyPoints.isFinite && legacyPoints > 0
              ? 1 / legacyPoints
              : null);
      _pointValueController.text = pointValue?.toString() ?? '';
      _maxClaimPercentageController.text =
          data['loyaltyMaxClaimPercent']?.toString() ?? '';
      _enableAccountingModule = _readFlag(data['accountingModule']);
      _instantUpiQr = _readFlag(data['paymentUpi']);
      _cardPaymentSettlements = _readFlag(data['paymentCard']);
      _automatedReminders = _readFlag(data['paymentReminders']);
      _darkMode = _readFlag(data['darkMode']);
      ref.read(appDarkModeProvider.notifier).state = (_darkMode == true);
      _language = data['language']?.toString();
      _pushNotifications = _readFlag(data['notifications']);
      _emailDigest = _readFlag(data['emailDigest']);
      _publicProfile = _readFlag(data['publicProfile']);
      _twoFactorAuth = _readFlag(data['twoFactor']);
      _dataAnalytics = _readFlag(data['dataSharing']);
      _betaClubApplied = _readFlag(data['betaClubApplied']);
      _baseline = _formValues();
      _loadError = null;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _displayTitleController.dispose();

    // Dispose transaction prefix controllers
    _salePrefixController.dispose();
    _creditNotePrefixController.dispose();
    _saleOrderPrefixController.dispose();
    _purchaseOrderPrefixController.dispose();
    _estimatePrefixController.dispose();
    _proformaPrefixController.dispose();
    _deliveryChallanPrefixController.dispose();
    _paymentInPrefixController.dispose();

    // Dispose profile controllers
    _businessNameController.dispose();
    _phoneNumberController.dispose();
    _gstinController.dispose();
    _emailController.dispose();
    _booksDateController.dispose();
    _pincodeController.dispose();
    _addressController.dispose();

    // Dispose loyalty program controllers
    _spendRequiredController.dispose();
    _pointValueController.dispose();
    _maxClaimPercentageController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 950;
    if (_baseline == null) {
      return Center(
        child: _loadError == null
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_loadError!, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () {
                      setState(() => _loadError = null);
                      _loadSettings();
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
      );
    }
    return AbsorbPointer(
      absorbing: _isSaving,
      child: _showCustomization
          ? _buildCustomizationView(context, isMobile, !isMobile)
          : _buildPrimarySettingsView(context, isMobile, !isMobile),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // PRIMARY SETTINGS VIEW (Default view matching UI images)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildPrimarySettingsView(
    BuildContext context,
    bool isMobile,
    bool isMacOS,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0B1120) : Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 32,
            vertical: 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPrimaryHeader(isMobile),
              const SizedBox(height: 28),

              // 1. Notifications Section
              _buildPrimarySectionHeader(
                icon: LucideIcons.bell,
                title: 'Notifications',
              ),
              const SizedBox(height: 12),
              _buildSettingsCard(
                children: [
                  _buildSwitchRow(
                    title: 'Push Notifications',
                    subtitle:
                        'Receive real-time alerts for updates and activities.',
                    value: _pushNotifications,
                    onChanged: (val) =>
                        setState(() => _pushNotifications = val),
                  ),
                  _buildDivider(),
                  _buildSwitchRow(
                    title: 'Email Digest',
                    subtitle:
                        'Receive a weekly summary of your financial activity.',
                    value: _emailDigest,
                    onChanged: (val) => setState(() => _emailDigest = val),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // 3. Customer Loyalty Program Section
              _buildPrimarySectionHeader(
                icon: LucideIcons.award,
                title: 'Customer Loyalty Program',
              ),
              const SizedBox(height: 12),
              _buildSettingsCard(
                children: [
                  _buildSwitchRow(
                    title: 'Enable Loyalty Points',
                    subtitle: 'Reward customers with points for purchases.',
                    value: _enableLoyaltyPoints,
                    onChanged: (val) =>
                        setState(() => _enableLoyaltyPoints = val),
                  ),
                  _buildDivider(),
                  _buildInputSettingRow(
                    title: 'Spend required for 1 point',
                    subtitle:
                        'Amount in ₹ a customer must spend on an invoice to earn 1 loyalty point.',
                    controller: _spendRequiredController,
                    unitSuffix: '₹',
                  ),
                  _buildDivider(),
                  _buildInputSettingRow(
                    title: 'Value of 1 point',
                    subtitle: 'Discount in ₹ a customer receives for 1 point.',
                    controller: _pointValueController,
                    unitSuffix: '₹',
                  ),
                  _buildDivider(),
                  _buildInputSettingRow(
                    title: 'Max Claim Percentage',
                    subtitle:
                        "Maximum percentage of a customer's total points they can claim per invoice.",
                    controller: _maxClaimPercentageController,
                    unitSuffix: '%',
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // 4. Privacy & Security Section
              _buildPrimarySectionHeader(
                icon: LucideIcons.shield,
                title: 'Privacy & Security',
              ),
              const SizedBox(height: 12),
              _buildSettingsCard(
                children: [
                  _buildSwitchRow(
                    title: 'Public Profile',
                    subtitle: 'Allow other users on the platform to find you.',
                    value: _publicProfile,
                    onChanged: (val) => setState(() => _publicProfile = val),
                  ),
                  _buildDivider(),
                  _buildSwitchRow(
                    title: 'Two-Factor Authentication',
                    subtitle: 'Add an extra layer of security to your account.',
                    value: _twoFactorAuth,
                    onChanged: (val) => setState(() => _twoFactorAuth = val),
                  ),
                  _buildDivider(),
                  _buildSwitchRow(
                    title: 'Data & Analytics',
                    subtitle:
                        'Allow usage data to be collected to improve experience.',
                    value: _dataAnalytics,
                    onChanged: (val) => setState(() => _dataAnalytics = val),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // 5. Data Migration & Bulk Import (CSV) Section
              const SizedBox(height: 32),

              // 6. Save Changes Button (Bottom-Right)
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _isSaving
                      ? null
                      : () => _saveSettings(
                          successMessage: 'Settings saved successfully!',
                        ),
                  icon: const Icon(LucideIcons.save, size: 16),
                  label: Text(
                    _isSaving ? 'Saving...' : 'Save Changes',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 96),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryHeader(bool isMobile) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final subtitleColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Settings',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                  letterSpacing: -0.5,
                ),
              ),
              _buildCustomizationButton(),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Manage your application preferences and system configurations.',
            style: TextStyle(fontSize: 13, color: subtitleColor),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: titleColor,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Manage your application preferences and system configurations.',
              style: TextStyle(fontSize: 13, color: subtitleColor),
            ),
          ],
        ),
        _buildCustomizationButton(),
      ],
    );
  }

  Widget _buildCustomizationButton() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return OutlinedButton.icon(
      onPressed: () {
        setState(() {
          _showCustomization = true;
        });
        ref.read(caStateProvider.notifier).fetchIcaiVerification();
      },
      icon: Icon(
        LucideIcons.slidersHorizontal,
        size: 15,
        color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
      ),
      label: Text(
        'Customization',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        foregroundColor:
            isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
        side: BorderSide(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  Widget _buildPrimarySectionHeader({
    required IconData icon,
    required String title,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF0C4A6E).withValues(alpha: 0.45)
                : const Color(0xFFE0F2FE),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsCard({required List<Widget> children}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildSwitchRow({
    required String title,
    required String subtitle,
    required bool? value,
    required ValueChanged<bool> onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF8FAFC)
                        : const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Switch(
            value: value ?? false,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF166534),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFCBD5E1),
            trackOutlineColor: MaterialStateProperty.all(Colors.transparent),
          ),
        ],
      ),
    );
  }

  Widget _buildInputSettingRow({
    required String title,
    required String subtitle,
    required TextEditingController controller,
    required String unitSuffix,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF8FAFC)
                        : const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFE2E8F0),
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: TextField(
                  controller: controller,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? const Color(0xFFF8FAFC)
                        : const Color(0xFF1E293B),
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 28,
                child: Text(
                  unitSuffix,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Divider(
      height: 1,
      thickness: 1,
      color: isDark ? const Color(0xFF1F2937) : const Color(0xFFF1F5F9),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // ADVANCED CUSTOMIZATION ENGINE VIEW (Existing full settings)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildCustomizationView(
    BuildContext context,
    bool isMobile,
    bool isMacOS,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF0B1120)
          : const Color(0xFFF8FAFC),
      appBar: isMobile
          ? AppBar(
              backgroundColor:
                  isDark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
              foregroundColor:
                  isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              toolbarHeight: 58,
              leading: IconButton(
                tooltip: 'Back to Settings',
                icon: const Icon(LucideIcons.arrowLeft, size: 20),
                onPressed: () => setState(() => _showCustomization = false),
              ),
              leadingWidth: 44,
              titleSpacing: 0,
              title: const Text(
                'Advanced Engine Configuration',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _buildDeployButton(),
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              if (!isMobile)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildMacOsBentoHero(isMobile),
                  ),
                ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverAppBarDelegate(
                  TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                    dividerColor: Colors.transparent,
                    indicatorColor: AppColors.primaryGreen,
                    labelColor: AppColors.primaryGreen,
                    unselectedLabelColor: AppColors.secondaryText,
                    labelStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    indicatorWeight: 3,
                    tabs: const [
                      Tab(text: 'Org Profile'),
                      Tab(text: 'General'),
                      Tab(text: 'Transaction'),
                      Tab(text: 'Print'),
                      Tab(text: 'Taxes & GST'),
                      Tab(text: 'Contacts'),
                      Tab(text: 'Accounting'),
                      Tab(text: 'Payment'),
                      Tab(text: 'FIN-PRO'),
                      Tab(text: 'PLD'),
                      Tab(text: 'Bulk Import & Export'),
                    ],
                  ),
                ),
              ),
            ];
          },
          body: TabBarView(
            controller: _tabController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildOrgProfileTab(),
              _buildGeneralTab(),
              _buildTransactionTab(),
              _buildPrintTab(),
              _buildTaxesGstTab(),
              _buildContactsTab(),
              _buildAccountingTab(),
              _buildPaymentTab(),
              const FinProSettingsTab(),
              _buildBetaClubTab(),
              _buildBulkImportExportTab(),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MACOS SOFT UI BENTO HERO
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMacOsBentoHero(bool isMobile) {
    return MacOsSoftUiBentoHero(
      title: 'Advanced System Configuration',
      mainValue: 'Settings & Switches',
      subtitle:
          'Manage organization profile, transaction prefixes, GST modes & printing setup',
      badgeText: 'PREFERENCES',
      badgeIcon: LucideIcons.sliders,
      isMobile: isMobile,
      chips: [
        MacOsBentoHeroChip(
          label: 'GST Mode',
          value: switch (_enableGstMode) {
            true => 'Active',
            false => 'Disabled',
            null => 'Unset',
          },
          icon: LucideIcons.shieldCheck,
          accentColor: const Color(0xFF166534),
        ),
        MacOsBentoHeroChip(
          label: 'Print Profile',
          value: _pageDim ?? 'Unset',
          icon: LucideIcons.printer,
          accentColor: const Color(0xFF2563EB),
        ),
        MacOsBentoHeroChip(
          label: 'Billing Style',
          value: _billingType ?? 'Unset',
          icon: LucideIcons.receipt,
          accentColor: const Color(0xFF7C3AED),
        ),
      ],
      trailingAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _showCustomization = false;
              });
            },
            icon: const Icon(LucideIcons.arrowLeft, size: 13),
            label: const Text(
              'Back to Settings',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.darkText,
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildDeployButton(),
        ],
      ),
    );
  }

  Widget _buildDeployButton() => ElevatedButton.icon(
    onPressed: _isSaving
        ? null
        : () => _saveSettings(successMessage: 'Configuration saved.'),
    icon: _isSaving
        ? const SizedBox(
            width: 13,
            height: 13,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : const Icon(LucideIcons.save, size: 13),
    label: Text(
      _isSaving ? 'Deploying...' : 'Deploy Config',
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
    ),
    style: ElevatedButton.styleFrom(
      backgroundColor: const Color(0xFF166534),
      foregroundColor: Colors.white,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );

  Widget _buildTransactionTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        children: [
          _buildTransactionHeaderSection(),
          const SizedBox(height: 16),
          _buildItemsTableSection(),
          const SizedBox(height: 16),
          _buildTaxesDiscountTotalsSection(),
          const SizedBox(height: 16),
          _buildMoreTransactionFeaturesSection(),
          const SizedBox(height: 16),
          _buildTransactionPrefixesSection(),
          const SizedBox(height: 16),
          _buildBillingTypeSection(),
          const SizedBox(height: 16),
          SettingsSectionCard(
            title: 'Sales Options',
            child: Column(
              children: [
                SettingsSwitchTile(
                  title: 'Allow Credit Sales',
                  value: _allowCreditSales,
                  onChanged: (value) =>
                      setState(() => _allowCreditSales = value),
                ),
                SettingsSwitchTile(
                  title: 'Show Product Pictures',
                  value: _showProductPictures,
                  onChanged: (value) =>
                      setState(() => _showProductPictures = value),
                ),
                if (ref.watch(currentSubscriptionLimitsProvider).valueOrNull
                    ?.tier.includes(BusinessTier.growth) == true)
                SettingsSwitchTile(
                  title: 'Kiosk Mode',
                  value: _kioskMode,
                  onChanged: (value) => setState(() => _kioskMode = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Widget _buildTransactionHeaderSection() {
    return SettingsSectionCard(
      title: 'Transaction Header',
      icon: const Icon(
        LucideIcons.layoutPanelTop,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsCheckbox(
            label: 'Invoice/Bill No.',
            value: _invoiceBillNo,
            onChanged: (v) {
              setState(() {
                _invoiceBillNo = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Add Time on Transactions',
            value: _addTimeOnTransactions,
            onChanged: (v) {
              setState(() {
                _addTimeOnTransactions = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Cash Sale by default',
            value: _cashSaleByDefault,
            onChanged: (v) {
              setState(() {
                _cashSaleByDefault = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Billing Name of Contacts',
            value: _billingNameOfContacts,
            onChanged: (v) {
              setState(() {
                _billingNameOfContacts = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Customers P.O. Details on Transactions',
            value: _customersPoDetails,
            onChanged: (v) {
              setState(() {
                _customersPoDetails = v ?? false;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildItemsTableSection() {
    return SettingsSectionCard(
      title: 'Items Table',
      icon: const Icon(
        LucideIcons.listTodo,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsCheckbox(
            label: 'Inclusive/Exclusive Tax on Rate(Price/Unit)',
            value: _inclusiveTaxOnRate,
            onChanged: (v) {
              setState(() {
                _inclusiveTaxOnRate = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Display Purchase Price of Items',
            value: _displayPurchasePrice,
            onChanged: (v) {
              setState(() {
                _displayPurchasePrice = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Show last 5 Sale Price of Items',
            value: _showLast5SalePrice,
            onChanged: (v) {
              setState(() {
                _showLast5SalePrice = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Show last 5 Purchase Price of Items',
            value: _showLast5PurchasePrice,
            onChanged: (v) {
              setState(() {
                _showLast5PurchasePrice = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Free Item Quantity',
            value: _freeItemQty,
            onChanged: (v) {
              setState(() {
                _freeItemQty = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Count',
            value: _count,
            onChanged: (v) {
              setState(() {
                _count = v ?? false;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTaxesDiscountTotalsSection() {
    return SettingsSectionCard(
      title: 'Taxes, Discount & Totals',
      icon: const Icon(
        LucideIcons.calculator,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsCheckbox(
            label: 'Transaction wise Tax',
            value: _transactionWiseTax,
            onChanged: (v) {
              setState(() {
                _transactionWiseTax = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Transaction wise Discount',
            value: _transactionWiseDiscount,
            onChanged: (v) {
              setState(() {
                _transactionWiseDiscount = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Round Off Total',
            value: _roundOffTotal,
            onChanged: (v) {
              setState(() {
                _roundOffTotal = v ?? false;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMoreTransactionFeaturesSection() {
    return SettingsSectionCard(
      title: 'More Transaction Features',
      icon: const Icon(
        LucideIcons.plusCircle,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((ref.watch(currentSubscriptionLimitsProvider).valueOrNull
                  ?.limit(BusinessQuota.eWayBills) ?? 0) > 0) ...[
          SettingsCheckbox(
            label: 'E-way bill no',
            value: _ewayBillNo,
            onChanged: (v) {
              setState(() {
                _ewayBillNo = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          ],
          SettingsCheckbox(
            label: 'Quick Entry',
            value: _quickEntry,
            onChanged: (v) {
              setState(() {
                _quickEntry = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Do not Show Invoice Preview',
            value: _doNotShowPreview,
            onChanged: (v) {
              setState(() {
                _doNotShowPreview = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Enable Passcode for transaction edit/delete',
            value: _passcodeForEditDelete,
            onChanged: (v) {
              setState(() {
                _passcodeForEditDelete = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Discount During Payments',
            value: _discountDuringPayments,
            onChanged: (v) {
              setState(() {
                _discountDuringPayments = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Link Payments to Invoices',
            value: _linkPaymentsToInvoices,
            onChanged: (v) {
              setState(() {
                _linkPaymentsToInvoices = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Due Dates and Payment Terms',
            value: _dueDatesTerms,
            onChanged: (v) {
              setState(() {
                _dueDatesTerms = v ?? false;
              });
            },
          ),
          const SizedBox(height: 8),
          SettingsCheckbox(
            label: 'Show Profit while making Sale Invoice',
            value: _showProfitOnSale,
            onChanged: (v) {
              setState(() {
                _showProfitOnSale = v ?? false;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionPrefixesSection() {
    return SettingsSectionCard(
      title: 'Transaction Prefixes',
      icon: const Icon(
        LucideIcons.edit,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.2,
        children: [
          SmallSettingsTextField(
            label: 'Sale',
            hint: 'INV-',
            controller: _salePrefixController,
          ),
          SmallSettingsTextField(
            label: 'Credit Note',
            hint: 'CN-',
            controller: _creditNotePrefixController,
          ),
          SmallSettingsTextField(
            label: 'Sale Order',
            hint: 'SO-',
            controller: _saleOrderPrefixController,
          ),
          SmallSettingsTextField(
            label: 'Purchase Order',
            hint: 'PO-',
            controller: _purchaseOrderPrefixController,
          ),
          SmallSettingsTextField(
            label: 'Estimate',
            hint: 'EST-',
            controller: _estimatePrefixController,
          ),
          SmallSettingsTextField(
            label: 'Proforma Invoice',
            hint: 'PRO-',
            controller: _proformaPrefixController,
          ),
          SmallSettingsTextField(
            label: 'Delivery Challan',
            hint: 'DC-',
            controller: _deliveryChallanPrefixController,
          ),
          SmallSettingsTextField(
            label: 'Payment In',
            hint: 'PAY-',
            controller: _paymentInPrefixController,
          ),
        ],
      ),
    );
  }

  Widget _buildBillingTypeSection() {
    return SettingsSectionCard(
      title: 'Billing Type',
      icon: const Icon(
        LucideIcons.settings2,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Row(
        children: [
          Expanded(
            child: SettingsRadioTile<String>(
              label: 'Lite Sale',
              value: 'Lite',
              groupValue: _billingType,
              onChanged: (v) {
                setState(() {
                  _billingType = v;
                });
              },
            ),
          ),
          Expanded(
            child: SettingsRadioTile<String>(
              label: 'Full Sale',
              value: 'Full',
              groupValue: _billingType,
              onChanged: (v) {
                setState(() {
                  _billingType = v;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneralTab() {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        children: [
          if (isMobile)
            Column(
              children: [
                _buildApplicationCoreSection(),
                const SizedBox(height: 16),
                _buildWarehousingSection(),
                const SizedBox(height: 16),
                _buildOperationalFeaturesSection(),
                const SizedBox(height: 16),
                _buildIntegritySection(),
                const SizedBox(height: 16),
                _buildNotificationsSection(),
                const SizedBox(height: 16),
                _buildPrivacySecuritySection(),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _buildApplicationCoreSection(),
                      const SizedBox(height: 16),
                      _buildOperationalFeaturesSection(),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      _buildWarehousingSection(),
                      const SizedBox(height: 16),
                      _buildIntegritySection(),
                      const SizedBox(height: 16),
                      _buildNotificationsSection(),
                      const SizedBox(height: 16),
                      _buildPrivacySecuritySection(),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Widget _buildApplicationCoreSection() {
    return SettingsSectionCard(
      title: 'Application Core',
      icon: const Icon(
        LucideIcons.cpu,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Security Passcode',
            subtitle: 'Validate auth tokens before destructive operations.',
            value: _securityPasscode,
            onChanged: (v) {
              setState(() {
                _securityPasscode = v;
              });
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Prevent Negative Inventory',
            subtitle: 'Restrict invoicing items when stock level <= 0.',
            value: _preventNegativeInventory,
            onChanged: (v) {
              setState(() {
                _preventNegativeInventory = v;
              });
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Lock Contact Generation',
            subtitle:
                'Prevent new customer/supplier records within standard forms.',
            value: _lockContactGeneration,
            onChanged: (v) {
              setState(() {
                _lockContactGeneration = v;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildWarehousingSection() {
    return SettingsSectionCard(
      title: 'Warehousing',
      icon: const Icon(
        LucideIcons.repeat,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Godown Links',
            value: _godownLinks,
            onChanged: (v) {
              setState(() {
                _godownLinks = v;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildIntegritySection() {
    return SettingsSectionCard(
      title: 'Integrity',
      icon: const Icon(
        LucideIcons.database,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Auto Backup',
            value: _autoBackup,
            onChanged: (v) {
              setState(() {
                _autoBackup = v;
              });
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Audit Trail',
            value: _auditTrail,
            onChanged: (v) {
              setState(() {
                _auditTrail = v;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOperationalFeaturesSection() {
    return SettingsSectionCard(
      title: 'Operational Features',
      icon: const Icon(
        LucideIcons.package,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Activate Delivery Challans',
            value: _activateDeliveryChallans,
            onChanged: (v) {
              setState(() {
                _activateDeliveryChallans = v;
              });
            },
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                SettingsCheckbox(
                  label: 'Reverse Goods Logic',
                  value: _reverseGoodsLogic,
                  onChanged: (v) {
                    setState(() {
                      _reverseGoodsLogic = v;
                    });
                  },
                ),
                SettingsCheckbox(
                  label: 'Display Amount',
                  value: _displayAmount,
                  onChanged: (v) {
                    setState(() {
                      _displayAmount = v;
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationsSection() {
    return SettingsSectionCard(
      title: 'Notifications',
      icon: const Icon(
        LucideIcons.bell,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Push Notifications',
            subtitle: 'Receive real-time alerts for updates and activities.',
            value: _pushNotifications,
            onChanged: (v) {
              setState(() {
                _pushNotifications = v;
              });
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Email Digest',
            subtitle: 'Receive a weekly summary of your financial activity.',
            value: _emailDigest,
            onChanged: (v) {
              setState(() {
                _emailDigest = v;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacySecuritySection() {
    return SettingsSectionCard(
      title: 'Privacy & Security',
      icon: const Icon(
        LucideIcons.shield,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Public Profile',
            subtitle: 'Allow other users on the platform to find you.',
            value: _publicProfile,
            onChanged: (v) {
              setState(() {
                _publicProfile = v;
              });
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Two-Factor Authentication',
            subtitle: 'Add an extra layer of security to your account.',
            value: _twoFactorAuth,
            onChanged: (v) {
              setState(() {
                _twoFactorAuth = v;
              });
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Data & Analytics',
            subtitle: 'Allow usage data to be collected to improve experience.',
            value: _dataAnalytics,
            onChanged: (v) {
              setState(() {
                _dataAnalytics = v;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOrgProfileTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Branding Section
          _buildBrandingSection(),
          const SizedBox(height: 24),

          // Business Details
          SettingsSectionCard(
            title: 'Business Details',
            child: Column(
              children: [
                SettingsTextField(
                  label: 'Business Name',
                  isRequired: true,
                  hint: 'Enter business name',
                  prefixIcon: LucideIcons.building,
                  controller: _businessNameController,
                ),
                const SizedBox(height: 16),
                SettingsTextField(
                  label: 'Phone Number',
                  hint: 'Enter mobile no.',
                  prefixIcon: LucideIcons.phone,
                  controller: _phoneNumberController,
                ),
                const SizedBox(height: 16),
                SettingsTextField(
                  label: 'GSTIN Reference',
                  hint: 'Enter 15-character GSTIN',
                  prefixIcon: LucideIcons.fileDigit,
                  controller: _gstinController,
                ),
                const SizedBox(height: 16),
                SettingsTextField(
                  label: 'Contact Email ID',
                  hint: 'Enter email address',
                  prefixIcon: LucideIcons.mail,
                  controller: _emailController,
                ),
                const SizedBox(height: 16),
                SettingsTextField(
                  label: 'Books Beginning Date',
                  hint: 'YYYY-MM-DD',
                  prefixIcon: LucideIcons.calendar,
                  controller: _booksDateController,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Localization
          SettingsSectionCard(
            title: 'Localization',
            child: Column(
              children: [
                SettingsDropdown(
                  label: 'Business Vertical Type',
                  items: const [
                    'Retail',
                    'Wholesale Distributor',
                    'Service Provider',
                  ],
                  value:
                      const [
                        'Retail',
                        'Wholesale Distributor',
                        'Service Provider',
                      ].contains(_businessVertical)
                      ? _businessVertical
                      : 'Retail',
                  onChanged: (v) {
                    setState(() {
                      _businessVertical = v;
                    });
                  },
                ),
                const SizedBox(height: 16),
                SettingsDropdown(
                  label: 'Business Category',
                  items: const [
                    'Grocery',
                    'Automobile',
                    'Apparel & Clothing',
                    'Electronics',
                    'Pharmaceutical',
                  ],
                  value:
                      const [
                        'Grocery',
                        'Automobile',
                        'Apparel & Clothing',
                        'Electronics',
                        'Pharmaceutical',
                      ].contains(_businessCategory)
                      ? _businessCategory
                      : 'Grocery',
                  onChanged: (v) {
                    setState(() {
                      _businessCategory = v;
                    });
                  },
                ),
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    const states = [
                      '01 - Jammu and Kashmir',
                      '02 - Himachal Pradesh',
                      '03 - Punjab',
                      '04 - Chandigarh',
                      '05 - Uttarakhand',
                      '06 - Haryana',
                      '07 - Delhi',
                      '08 - Rajasthan',
                      '09 - Uttar Pradesh',
                      '10 - Bihar',
                      '11 - Sikkim',
                      '12 - Arunachal Pradesh',
                      '13 - Nagaland',
                      '14 - Manipur',
                      '15 - Mizoram',
                      '16 - Tripura',
                      '17 - Meghalaya',
                      '18 - Assam',
                      '19 - West Bengal',
                      '20 - Jharkhand',
                      '21 - Odisha',
                      '22 - Chhattisgarh',
                      '23 - Madhya Pradesh',
                      '24 - Gujarat',
                      '26 - Dadra and Nagar Haveli and Daman and Diu',
                      '27 - Maharashtra',
                      '29 - Karnataka',
                      '30 - Goa',
                      '31 - Lakshadweep',
                      '32 - Kerala',
                      '33 - Tamil Nadu',
                      '34 - Puducherry',
                      '35 - Andaman and Nicobar Islands',
                      '36 - Telangana',
                      '37 - Andhra Pradesh',
                      '38 - Ladakh',
                      '97 - Other Territory',
                    ];
                    final state = _stateRegistered;
                    final resolvedState = state == null || state.isEmpty
                        ? null
                        : states.firstWhere(
                            (item) =>
                                item == state ||
                                item.split(' - ').last == state,
                            orElse: () => state,
                          );
                    return SettingsDropdown(
                      label: 'State Registered',
                      items: states,
                      value: resolvedState,
                      onChanged: (v) {
                        setState(() {
                          _stateRegistered = v?.split(' - ').last;
                        });
                      },
                    );
                  },
                ),
                const SizedBox(height: 16),
                SettingsTextField(
                  label: 'Pincode',
                  hint: '6 digit code',
                  prefixIcon: LucideIcons.mapPin,
                  controller: _pincodeController,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Physical Presence
          SettingsSectionCard(
            title: 'Physical Presence',
            child: SettingsTextField(
              label: 'Full Registered Address',
              hint: 'Enter detailed operating address...',
              maxLines: 4,
              controller: _addressController,
            ),
          ),
          const SizedBox(height: 24),

          // Authorized E-Signature
          _buildSignatureSection(),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Future<String> _xFileToDataUrl(XFile pickedFile) async {
    if (await pickedFile.length() > 5 * 1024 * 1024) {
      throw const FormatException('Choose an image smaller than 5 MB.');
    }
    final bytes = await pickedFile.readAsBytes();
    if (bytes.isEmpty) throw const FormatException('The image file is empty.');
    final pathLower = pickedFile.path.toLowerCase();
    final mime = pathLower.endsWith('.png')
        ? 'image/png'
        : pathLower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  Widget _buildImagePreview(
    String src, {
    required BoxFit fit,
    double? width,
    double? height,
  }) {
    if (src.startsWith('data:image/')) {
      final commaIdx = src.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(src.substring(commaIdx + 1));
          return Image.memory(bytes, fit: fit, width: width, height: height);
        } catch (_) {}
      }
    }
    if (src.startsWith('http://') || src.startsWith('https://')) {
      return Image.network(
        src,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => const Center(
          child: Icon(LucideIcons.imageOff, color: AppColors.secondaryText),
        ),
      );
    }
    return Image.file(
      File(src),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, _, _) => const Center(
        child: Icon(LucideIcons.imageOff, color: AppColors.secondaryText),
      ),
    );
  }

  Future<void> _pickLogoImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 800,
      );
      if (pickedFile != null) {
        final pathLower = pickedFile.path.toLowerCase();
        if (pathLower.endsWith('.pdf')) {
          if (mounted) {
            AppSnackbar.show(
              context,
              "Invalid file format: PDFs are not allowed. Please choose an image.",
              type: SnackType.error,
            );
          }
          return;
        }

        final dataUrl = await _xFileToDataUrl(pickedFile);
        if (!mounted || _isSaving) return;
        setState(() {
          _logoPath = dataUrl;
        });

        if (mounted) {
          AppSnackbar.show(
            context,
            "Logo selected! Tap Deploy Config to save.",
            type: SnackType.success,
          );
        }
      }
    } catch (e) {
      debugPrint('Error picking logo: $e');
      if (mounted) {
        AppSnackbar.show(
          context,
          "Failed to access gallery: $e.",
          type: SnackType.error,
        );
      }
    }
  }

  Future<void> _pickSignatureImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 900,
      );
      if (pickedFile != null) {
        final pathLower = pickedFile.path.toLowerCase();
        if (pathLower.endsWith('.pdf')) {
          if (mounted) {
            AppSnackbar.show(
              context,
              "Invalid file format: PDFs are not allowed. Please choose an image (PNG/JPG).",
              type: SnackType.error,
            );
          }
          return;
        }

        final dataUrl = await _xFileToDataUrl(pickedFile);
        if (!mounted || _isSaving) return;
        setState(() {
          _signaturePath = dataUrl;
        });

        if (mounted) {
          AppSnackbar.show(
            context,
            "Signature selected! Tap Deploy Config to save.",
            type: SnackType.success,
          );
        }
      }
    } catch (e) {
      debugPrint('Error picking signature: $e');
      if (mounted) {
        AppSnackbar.show(
          context,
          "Failed to access gallery: $e.",
          type: SnackType.error,
        );
      }
    }
  }

  Widget _buildBrandingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Company Branding',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.darkText,
          ),
        ),
        const Text(
          'This data will be used automatically on all official invoices and emails.',
          style: TextStyle(fontSize: 11, color: AppColors.secondaryText),
        ),
        const SizedBox(height: 16),
        Center(
          child: GestureDetector(
            onTap: _pickLogoImage,
            child: Stack(
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: AppColors.tableBorder, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _logoPath != null && _logoPath!.isNotEmpty
                      ? ClipOval(
                          child: _buildImagePreview(
                            _logoPath!,
                            fit: BoxFit.cover,
                            width: 100,
                            height: 100,
                          ),
                        )
                      : const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              LucideIcons.camera,
                              color: AppColors.secondaryText,
                              size: 28,
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Add Logo',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.secondaryText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: AppColors.blue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.edit2,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_logoPath?.isNotEmpty == true)
          TextButton(
            onPressed: () => setState(() => _logoPath = null),
            child: const Text('Remove logo'),
          ),
      ],
    );
  }

  Widget _buildSignatureSection() {
    final hasSignature = _signaturePath != null && _signaturePath!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Authorized E-Signature',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.darkText,
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _pickSignatureImage,
          child: Container(
            width: double.infinity,
            height: 132,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasSignature
                    ? AppColors.primaryGreen
                    : AppColors.primaryGreen.withValues(alpha: 0.3),
                width: hasSignature ? 1.5 : 1,
                style: BorderStyle.solid,
              ),
            ),
            child: hasSignature
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: _buildImagePreview(
                          _signaturePath!,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            LucideIcons.checkCircle2,
                            color: AppColors.primaryGreen,
                            size: 14,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Signature Attached (Tap to Change)',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.primaryGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.uploadCloud,
                        color: AppColors.primaryGreen.withValues(alpha: 0.5),
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Upload Signature PNG',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tap to browse image from your device',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (hasSignature) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _signaturePath = null;
                });
              },
              icon: const Icon(LucideIcons.trash2, size: 13, color: Colors.red),
              label: const Text(
                'Remove Signature',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPrintTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        children: [
          _buildPrinterMechanismSection(),
          const SizedBox(height: 16),
          _buildInfoOverridesSection(),
          const SizedBox(height: 16),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Widget _buildPrinterMechanismSection() {
    return SettingsSectionCard(
      title: 'Printer Mechanism',
      icon: const Icon(
        LucideIcons.printer,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(child: _buildTypeToggleItem('REGULAR')),
                Expanded(child: _buildTypeToggleItem('THERMAL')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SettingsCheckbox(
            label: 'Repeat header on multi-sheet outputs',
            value: _repeatHeader,
            onChanged: (v) {
              setState(() {
                _repeatHeader = v ?? false;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTypeToggleItem(String type) {
    bool isSelected = _printerType == type;
    return GestureDetector(
      onTap: () {
        setState(() {
          _printerType = type;
          if (_pageDim == null ||
              _pageDim!.contains('Thermal') != (type == 'THERMAL')) {
            _pageDim = type == 'THERMAL' ? '3 Inch (Thermal)' : 'A4 Size';
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.purpleAccent : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          type,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.secondaryText,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoOverridesSection() {
    return SettingsSectionCard(
      title: 'Info Overrides',
      icon: const Icon(
        LucideIcons.edit3,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Display Title for Print',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 44,
            child: TextFormField(
              controller: _displayTitleController,
              onChanged: (v) => setState(() {}),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                prefixIcon: const Icon(
                  LucideIcons.building,
                  size: 18,
                  color: AppColors.secondaryText,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                'Page\nDim:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.tableBorder),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _pageDim,
                      icon: const Icon(LucideIcons.chevronDown, size: 16),
                      isExpanded: true,
                      items: {..._paperSizes, ?_pageDim}.map((String item) {
                        return DropdownMenuItem<String>(
                          value: item,
                          child: Text(
                            item,
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }).toList(),
                      onChanged: (v) {
                        setState(() {
                          _pageDim = v;
                          if (v != null) {
                            _printerType = v.contains('Thermal')
                                ? 'THERMAL'
                                : 'REGULAR';
                          }
                        });
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaxesGstTab() {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        children: [
          SettingsSectionCard(
            title: 'GST Matrix',
            icon: const Icon(
              LucideIcons.percent,
              size: 18,
              color: AppColors.primaryGreen,
            ),
            child: Column(
              children: [
                if (isMobile) ...[
                  SettingsSwitchTile(
                    title: 'Enable GST Mode',
                    value: _enableGstMode,
                    onChanged: (v) {
                      setState(() {
                        _enableGstMode = v;
                      });
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: SettingsCheckbox(
                      label: 'Apply Reverse Charge',
                      value: _applyReverseCharge,
                      onChanged: (v) {
                        setState(() {
                          _applyReverseCharge = v ?? false;
                        });
                      },
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  SettingsSwitchTile(
                    title: 'Force HSN Mandatory',
                    value: _forceHsnMandatory,
                    onChanged: (v) {
                      setState(() {
                        _forceHsnMandatory = v;
                      });
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: SettingsCheckbox(
                      label: 'Show Place of Supply',
                      value: _showPlaceOfSupply,
                      onChanged: (v) {
                        setState(() {
                          _showPlaceOfSupply = v ?? false;
                        });
                      },
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: SettingsSwitchTile(
                          title: 'Enable GST Mode',
                          value: _enableGstMode,
                          onChanged: (v) {
                            setState(() {
                              _enableGstMode = v;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: SettingsCheckbox(
                          label: 'Apply Reverse Charge',
                          value: _applyReverseCharge,
                          onChanged: (v) {
                            setState(() {
                              _applyReverseCharge = v ?? false;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  Row(
                    children: [
                      Expanded(
                        child: SettingsSwitchTile(
                          title: 'Force HSN Mandatory',
                          value: _forceHsnMandatory,
                          onChanged: (v) {
                            setState(() {
                              _forceHsnMandatory = v;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: SettingsCheckbox(
                          label: 'Show Place of Supply',
                          value: _showPlaceOfSupply,
                          onChanged: (v) {
                            setState(() {
                              _showPlaceOfSupply = v ?? false;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Widget _buildContactsTab() {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        children: [
          SettingsSectionCard(
            title: 'CRM Features',
            icon: const Icon(
              LucideIcons.users,
              size: 18,
              color: AppColors.primaryGreen,
            ),
            child: isMobile
                ? Column(
                    children: [
                      SettingsSwitchTile(
                        title: 'Contact Group Clustering',
                        value: _contactGroupClustering,
                        onChanged: (v) =>
                            setState(() => _contactGroupClustering = v),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SettingsSwitchTile(
                        title: 'Loyalty Contribution',
                        value: _enableLoyaltyPoints,
                        onChanged: (v) =>
                            setState(() => _enableLoyaltyPoints = v),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SettingsSwitchTile(
                        title: 'Active Status Badging',
                        value: _activeStatusBadging,
                        onChanged: (v) =>
                            setState(() => _activeStatusBadging = v),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SettingsSwitchTile(
                        title: 'Auto Reminders',
                        value: _autoReminders,
                        onChanged: (v) => setState(() => _autoReminders = v),
                      ),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            SettingsSwitchTile(
                              title: 'Contact Group Clustering',
                              value: _contactGroupClustering,
                              onChanged: (v) =>
                                  setState(() => _contactGroupClustering = v),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            SettingsSwitchTile(
                              title: 'Active Status Badging',
                              value: _activeStatusBadging,
                              onChanged: (v) =>
                                  setState(() => _activeStatusBadging = v),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 32),
                      Expanded(
                        child: Column(
                          children: [
                            SettingsSwitchTile(
                              title: 'Loyalty Contribution',
                              value: _enableLoyaltyPoints,
                              onChanged: (v) =>
                                  setState(() => _enableLoyaltyPoints = v),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            SettingsSwitchTile(
                              title: 'Auto Reminders',
                              value: _autoReminders,
                              onChanged: (v) =>
                                  setState(() => _autoReminders = v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Widget _buildAccountingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        children: [
          SettingsSectionCard(
            title: 'Double Entry Accounting',
            icon: const Icon(
              LucideIcons.bookOpen,
              size: 18,
              color: AppColors.primaryGreen,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enabling the accounting engine activates journal vouchers, ledger mapping, auto-balancing trial sheets, and real-time P&L generated directly from system debits and credits.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                SettingsSwitchTile(
                  title: 'Enable Full-Scale Accounting Module',
                  subtitle: 'Unlock advanced balance sheet mechanics.',
                  value: _enableAccountingModule,
                  onChanged: (v) => setState(() => _enableAccountingModule = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Widget _buildPaymentTab() => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
    child: _buildPaymentIntegrationRules(),
  );

  Widget _buildPaymentIntegrationRules() {
    return SettingsSectionCard(
      title: 'Payment Integration Rules',
      icon: const Icon(
        LucideIcons.link2,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Instant UPI Dynamic QR Generation',
            subtitle:
                'Embed auto-generated dynamic UPI QR codes on all invoices for instant customer scans.',
            value: _instantUpiQr,
            onChanged: (v) => setState(() => _instantUpiQr = v),
          ),
          const Divider(height: 24, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Card Payment Settlements',
            subtitle:
                'Support direct credit/debit card transactions (Visa, Mastercard, RuPay) during billing checkout.',
            value: _cardPaymentSettlements,
            onChanged: (v) => setState(() => _cardPaymentSettlements = v),
          ),
          const Divider(height: 24, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Automated Outstanding Reminders',
            subtitle:
                'Automatically ping customers via WhatsApp/SMS when invoice due date is near or elapsed.',
            value: _automatedReminders,
            onChanged: (v) => setState(() => _automatedReminders = v),
          ),
        ],
      ),
    );
  }

  Widget _buildBetaClubTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child:
          Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 400),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2C),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 30,
                      offset: const Offset(0, 15),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: -50,
                      right: -50,
                      child: Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.03),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -30,
                      left: -30,
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.02),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                                LucideIcons.crown,
                                color: Color(0xFFFFD700),
                                size: 64,
                              )
                              .animate(
                                onPlay: (controller) => controller.repeat(),
                              )
                              .shimmer(
                                duration: 2.seconds,
                                color: Colors.white30,
                              )
                              .moveY(
                                begin: -5,
                                end: 5,
                                duration: 1500.ms,
                                curve: Curves.easeInOutSine,
                              ),
                          const SizedBox(height: 32),
                          const Text(
                            'Partner launch Desk',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Gain exclusive early access to experimental features, AI-powered insights, and advanced integrations before they roll out to the public.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 14,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 40),
                          SizedBox(
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: () => setState(
                                () =>
                                    _betaClubApplied = _betaClubApplied != true,
                              ),
                              icon: const Icon(
                                LucideIcons.partyPopper,
                                size: 18,
                              ),
                              label: Text(
                                _betaClubApplied == true
                                    ? 'Withdraw application'
                                    : 'Apply for access',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFFD700),
                                foregroundColor: const Color(0xFF1E1E2C),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
              .animate()
              .scale(
                begin: const Offset(0.95, 0.95),
                duration: 400.ms,
                curve: Curves.easeOutBack,
              )
              .fadeIn(),
    );
  }

  Widget _buildBulkImportExportTab() {
    final isMobile = MediaQuery.of(context).size.width < 700;
    final modules = [
      (
        title: 'Products & Inventory',
        subtitle:
            'Import or download your complete product catalog, stock levels, HSN codes, and pricing.',
        icon: LucideIcons.package,
        accent: const Color(0xFF059669),
        bgTint: const Color(0xFFECFDF5),
      ),
      (
        title: 'Customers (CRM)',
        subtitle:
            'Bulk upload customer profiles, GSTINs, billing addresses, balances, and loyalty points.',
        icon: LucideIcons.users,
        accent: const Color(0xFF7C3AED),
        bgTint: const Color(0xFFF5F3FF),
      ),
      (
        title: 'Suppliers & Vendors',
        subtitle:
            'Import vendor contacts, bank/UPI details, GSTINs, and opening payable balances.',
        icon: LucideIcons.truck,
        accent: const Color(0xFF2563EB),
        bgTint: const Color(0xFFEFF6FF),
      ),
      (
        title: 'Purchase Bills & Orders',
        subtitle:
            'Import historical purchase bills, purchase orders, supplier totals, and tax records.',
        icon: LucideIcons.shoppingBag,
        accent: const Color(0xFF0D9488),
        bgTint: const Color(0xFFF0FDFA),
      ),
      (
        title: 'Sales Invoices',
        subtitle:
            'Import past sales invoices, GST/IRN metadata, payment modes, and due balances.',
        icon: LucideIcons.receipt,
        accent: const Color(0xFFDB2777),
        bgTint: const Color(0xFFFDF2F8),
      ),
      (
        title: 'HR & Staff Employees',
        subtitle:
            'Onboard your team in bulk with employee codes, roles, departments, and salary details.',
        icon: LucideIcons.userPlus,
        accent: const Color(0xFFD97706),
        bgTint: const Color(0xFFFFFBEB),
      ),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 14 : 24),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(isMobile ? 14 : 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    LucideIcons.database,
                    size: 18,
                    color: Color(0xFF15803D),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Data Migration & Bulk Import (CSV)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'One-time setup hub to bulk import or download backups across all business modules.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ...modules.map((m) {
              final downloadBtn = OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Preparing ${m.title} CSV export...'),
                      backgroundColor: const Color(0xFF14532D),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.download, size: 14),
                label: const Text(
                  'Download (CSV)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF334155),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );

              final importBtn = ElevatedButton.icon(
                onPressed: () {
                  if (m.title == 'Products & Inventory') {
                    showDialog(
                      context: context,
                      barrierDismissible: true,
                      builder: (_) => const ProductBulkImportDialog(),
                    );
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Select a CSV file to import ${m.title}.'),
                      backgroundColor: m.accent,
                    ),
                  );
                },
                icon: const Icon(LucideIcons.upload, size: 14),
                label: const Text(
                  'Bulk Import (CSV)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: m.accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: EdgeInsets.all(isMobile ? 12 : 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: isMobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: m.bgTint,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(m.icon, size: 18, color: m.accent),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  m.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            m.subtitle,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: downloadBtn),
                              const SizedBox(width: 8),
                              Expanded(child: importBtn),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: m.bgTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(m.icon, size: 20, color: m.accent),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  m.subtitle,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          downloadBtn,
                          const SizedBox(width: 8),
                          importBtn,
                        ],
                      ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar);

  final TabBar _tabBar;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
        border: Border(
          bottom: BorderSide(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
      ),
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}
