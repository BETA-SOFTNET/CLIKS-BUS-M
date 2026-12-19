import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../core/network/cliks_auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/account_provider.dart';
import '../../billing/audit_center/providers/ca_state_provider.dart';
import '../widgets/settings_form_widgets.dart';
import '../../../widgets/app_ui_kit.dart';
import '../../../widgets/bento/bento.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Print Tab State
  String _printerType = 'REGULAR';
  bool _repeatHeader = true;
  final TextEditingController _displayTitleController = TextEditingController(
    text: 'My Super Company',
  );
  String _pageDim = 'A4 Size';

  // Taxes & GST State
  bool _enableGstMode = true;
  bool _forceHsnMandatory = true;
  bool _applyReverseCharge = false;
  bool _showPlaceOfSupply = true;

  // Contacts State
  bool _contactGroupClustering = false;
  bool _loyaltyContribution = true;
  bool _activeStatusBadging = false;
  bool _autoReminders = true;

  // Accounting State
  bool _enableAccountingModule = false;

  // Payment State
  bool _instantUpiQr = true;
  bool _cardPaymentSettlements = false;
  bool _automatedReminders = true;

  // FIN-PRO State
  bool _multiCurrencyLedgers = false;
  bool _aiCashflowProjections = true;
  bool _smartAuditGstSync = false;

  // Transaction Tab State
  bool _invoiceBillNo = true;
  bool _addTimeOnTransactions = false;
  bool _cashSaleByDefault = false;
  bool _billingNameOfContacts = false;
  bool _customersPoDetails = false;

  // Items Table State
  bool _inclusiveTaxOnRate = true;
  bool _displayPurchasePrice = true;
  bool _showLast5SalePrice = false;
  bool _showLast5PurchasePrice = false;
  bool _freeItemQty = false;
  bool _count = false;

  // Taxes, Discount & Totals State
  bool _transactionWiseTax = false;
  bool _transactionWiseDiscount = false;
  bool _roundOffTotal = true;

  // More Transaction Features State
  bool _ewayBillNo = false;
  bool _quickEntry = false;
  bool _doNotShowPreview = false;
  bool _passcodeForEditDelete = false;
  bool _discountDuringPayments = false;
  bool _linkPaymentsToInvoices = false;
  bool _dueDatesTerms = false;
  bool _showProfitOnSale = false;

  // Transaction Prefixes Controllers
  final TextEditingController _salePrefixController = TextEditingController(
    text: 'INV-',
  );
  final TextEditingController _creditNotePrefixController =
      TextEditingController(text: 'CN-');
  final TextEditingController _saleOrderPrefixController =
      TextEditingController(text: 'SO-');
  final TextEditingController _purchaseOrderPrefixController =
      TextEditingController(text: 'PO-');
  final TextEditingController _estimatePrefixController = TextEditingController(
    text: 'EST-',
  );
  final TextEditingController _proformaPrefixController = TextEditingController(
    text: 'PRO-',
  );
  final TextEditingController _deliveryChallanPrefixController =
      TextEditingController(text: 'DC-');
  final TextEditingController _paymentInPrefixController =
      TextEditingController(text: 'PAY-');

  // Billing Type
  String _billingType = 'Full';

  // General Tab State
  bool _securityPasscode = false;
  bool _preventNegativeInventory = false;
  bool _lockContactGeneration = false;
  bool _godownLinks = false;
  bool _autoBackup = true;
  bool _auditTrail = true;
  bool _activateDeliveryChallans = true;
  bool _reverseGoodsLogic = true;
  bool _displayAmount = false;
  bool _darkMode = false;
  String _language = 'EN-US (English)';
  bool _pushNotifications = true;
  bool _emailDigest = false;
  bool _publicProfile = false;
  bool _twoFactorAuth = true;
  bool _dataAnalytics = false;

  // Customization & Loyalty State (Image 1, 2, 3)
  bool _showCustomization = false;
  bool _enableLoyaltyPoints = true;
  String _selectedMigrationModule = 'Products & Inventory';
  final TextEditingController _spendRequiredController = TextEditingController(
    text: '100',
  );
  final TextEditingController _pointsPerDiscountController =
      TextEditingController(text: '1');
  final TextEditingController _maxClaimPercentageController =
      TextEditingController(text: '50');

  // Org Profile State
  final TextEditingController _businessNameController = TextEditingController(
    text: 'Cliks Business',
  );
  final TextEditingController _phoneNumberController = TextEditingController(
    text: '9876543210',
  );
  final TextEditingController _gstinController = TextEditingController(
    text: '27AAAAA0000A1Z5',
  );
  final TextEditingController _emailController = TextEditingController(
    text: 'contact@cliks.business',
  );
  final TextEditingController _booksDateController = TextEditingController(
    text: '01-04-2026',
  );
  final TextEditingController _pincodeController = TextEditingController(
    text: '400001',
  );
  final TextEditingController _addressController = TextEditingController(
    text: '123 Business Park, Mumbai, Maharashtra',
  );

  String _businessVertical = 'Retail';
  String _businessCategory = 'Grocery';
  String _stateRegistered = 'Maharashtra';
  String? _logoPath;
  String? _signaturePath;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 9, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _fetchSettings();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    try {
      final response = await CliksAuthService.instance.sendAuthorized(
        method: 'GET',
        endpoint: '/profile',
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint('[PROFILE API] GET /profile failed: ${response.statusCode}');
        return;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;
      final profile = decoded['data'] as Map<String, dynamic>? ?? decoded;
      final rawSettings = profile['settings'];
      Map<String, dynamic> settingsMap = {};
      if (rawSettings is String && rawSettings.trim().isNotEmpty) {
        final parsed = jsonDecode(rawSettings);
        if (parsed is Map<String, dynamic>) {
          settingsMap = parsed;
        }
      } else if (rawSettings is Map<String, dynamic>) {
        settingsMap = rawSettings;
      }
      // Merge top-level profile fallbacks
      if ((settingsMap['companyName'] == null ||
              settingsMap['companyName'].toString().isEmpty) &&
          profile['business_name'] != null) {
        settingsMap['companyName'] = profile['business_name'];
      }
      if ((settingsMap['email'] == null ||
              settingsMap['email'].toString().isEmpty) &&
          profile['email'] != null) {
        settingsMap['email'] = profile['email'];
      }
      if ((settingsMap['phone'] == null ||
              settingsMap['phone'].toString().isEmpty) &&
          profile['phone'] != null) {
        settingsMap['phone'] = profile['phone'];
      }
      if ((settingsMap['gstinRef'] == null ||
              settingsMap['gstinRef'].toString().isEmpty) &&
          profile['gstin'] != null) {
        settingsMap['gstinRef'] = profile['gstin'];
      }
      if ((settingsMap['stateRegistered'] == null ||
              settingsMap['stateRegistered'].toString().isEmpty) &&
          profile['state_registered'] != null) {
        settingsMap['stateRegistered'] = profile['state_registered'];
      }
      if ((settingsMap['registeredAddress'] == null ||
              settingsMap['registeredAddress'].toString().isEmpty) &&
          profile['address'] != null) {
        settingsMap['registeredAddress'] = profile['address'];
      }
      if ((settingsMap['pincode'] == null ||
              settingsMap['pincode'].toString().isEmpty) &&
          profile['pincode'] != null) {
        settingsMap['pincode'] = profile['pincode'];
      }
      if (settingsMap.isNotEmpty) {
        _applySettingsData(settingsMap);
      }
    } catch (e) {
      debugPrint('[PROFILE API] Error fetching profile: $e');
    }
  }

  Future<void> _saveSettings({required String successMessage}) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final langCode = _language.contains('HI')
          ? 'HI-IN'
          : _language.contains('TA')
          ? 'TA-IN'
          : 'EN-US';
      final payload = <String, dynamic>{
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
        'billingType': _billingType.toLowerCase(),
        'prefixSale': _salePrefixController.text.trim(),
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
        'printerType': _printerType.toLowerCase(),
        'repeatHeader': _repeatHeader,
        'paperSize': _pageDim,
        'displayTitlePrint': _displayTitleController.text.trim(),
        'enableGst': _enableGstMode,
        'hsnCode': _forceHsnMandatory,
        'reverseCharge': _applyReverseCharge,
        'placeSupply': _showPlaceOfSupply,
        'partyGroup': _contactGroupClustering,
        'partyStatus': _activeStatusBadging,
        'loyalty': _loyaltyContribution,
        'loyaltyEnabled': _enableLoyaltyPoints,
        'payReminder': _autoReminders,
        'loyaltyRsPer1Point':
            int.tryParse(_spendRequiredController.text.trim()) ?? 100,
        'loyaltyPointsPer1Rs':
            int.tryParse(_pointsPerDiscountController.text.trim()) ?? 100,
        'loyaltyMaxClaimPercent':
            int.tryParse(_maxClaimPercentageController.text.trim()) ?? 50,
        'accountingModule': _enableAccountingModule,
        'paymentUpi': _instantUpiQr,
        'paymentCard': _cardPaymentSettlements,
        'paymentReminders': _automatedReminders,
        'darkMode': _darkMode,
        'language': langCode,
        'notifications': _pushNotifications,
        'emailDigest': _emailDigest,
        'publicProfile': _publicProfile,
        'twoFactor': _twoFactorAuth,
        'dataSharing': _dataAnalytics,
      };
      var methodUsed = 'PUT';
      var response = await CliksAuthService.instance.sendAuthorized(
        method: methodUsed,
        endpoint: '/settings',
        body: payload,
      );
      debugPrint(
        '[SETTINGS API] $methodUsed /settings | status=${response.statusCode} | body=${response.body}',
      );
      if (response.statusCode == 404 || response.statusCode == 405) {
        methodUsed = 'POST';
        response = await CliksAuthService.instance.sendAuthorized(
          method: methodUsed,
          endpoint: '/settings',
          body: payload,
        );
        debugPrint(
          '[SETTINGS API] $methodUsed /settings | status=${response.statusCode} | body=${response.body}',
        );
      }
      if (response.statusCode == 404 || response.statusCode == 405) {
        methodUsed = 'PATCH';
        response = await CliksAuthService.instance.sendAuthorized(
          method: methodUsed,
          endpoint: '/settings',
          body: payload,
        );
        debugPrint(
          '[SETTINGS API] $methodUsed /settings | status=${response.statusCode} | body=${response.body}',
        );
      }
      if (!mounted) return;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        AppSnackbar.show(context, successMessage, type: SnackType.success);
        await _fetchSettings();
        await _fetchProfile();
      } else {
        String errDetail = 'HTTP ${response.statusCode}';
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map && parsed['message'] != null) {
            errDetail = parsed['message'].toString();
          }
        } catch (_) {}
        AppSnackbar.show(
          context,
          'Failed to save settings ($errDetail)',
          type: SnackType.error,
        );
      }
    } catch (e) {
      debugPrint('[SETTINGS API] Error saving settings: $e');
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Error saving settings: $e',
        type: SnackType.error,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _fetchSettings() async {
    try {
      final response = await CliksAuthService.instance.sendAuthorized(
        method: 'GET',
        endpoint: '/settings',
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          '[SETTINGS API] GET /settings failed: ${response.statusCode}',
        );
        return;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;
      final data = decoded['data'] as Map<String, dynamic>? ?? decoded;
      _applySettingsData(data);
    } catch (e) {
      debugPrint('[SETTINGS API] Error fetching settings: $e');
    }
  }

  void _applySettingsData(Map<String, dynamic> data) {
    if (!mounted) return;

    bool boolVal(String key, bool fallback) {
      final v = data[key];
      if (v is bool) return v;
      if (v is num) return v != 0;
      if (v is String) return v.toLowerCase() == 'true' || v == '1';
      return fallback;
    }

    String strVal(String key, String fallback) {
      final v = data[key]?.toString().trim();
      return (v != null && v.isNotEmpty) ? v : fallback;
    }

    setState(() {
      // Org Profile
      _businessNameController.text = strVal(
        'companyName',
        _businessNameController.text,
      );
      _phoneNumberController.text = data['phone']?.toString() ?? '';
      _gstinController.text = data['gstinRef']?.toString() ?? '';
      _emailController.text = strVal('email', _emailController.text);
      _booksDateController.text = data['booksBeginDate']?.toString() ?? '';
      _businessVertical = strVal('businessVerticalType', _businessVertical);
      _businessCategory = strVal('businessCategory', _businessCategory);
      _stateRegistered = strVal('stateRegistered', _stateRegistered);
      _pincodeController.text = data['pincode']?.toString() ?? '';
      _addressController.text = data['registeredAddress']?.toString() ?? '';
      if (data['logoUrl'] != null && data['logoUrl'].toString().isNotEmpty) {
        _logoPath = data['logoUrl'].toString();
      }
      if (data['signatureUrl'] != null &&
          data['signatureUrl'].toString().isNotEmpty) {
        _signaturePath = data['signatureUrl'].toString();
      }

      // General
      _securityPasscode = boolVal('passcode', _securityPasscode);
      _preventNegativeInventory = boolVal(
        'negativeStock',
        _preventNegativeInventory,
      );
      _lockContactGeneration = boolVal('blockParties', _lockContactGeneration);
      _activateDeliveryChallans = boolVal(
        'deliveryChallan',
        _activateDeliveryChallans,
      );
      _godownLinks = boolVal('godown', _godownLinks);
      _autoBackup = boolVal('autoBackup', _autoBackup);
      _auditTrail = boolVal('auditTrail', _auditTrail);
      _reverseGoodsLogic = boolVal('reverseGoodsLogic', _reverseGoodsLogic);
      _displayAmount = boolVal('displayAmountChallan', _displayAmount);

      // Transaction & Items
      _invoiceBillNo = boolVal('invoiceBillNo', _invoiceBillNo);
      _addTimeOnTransactions = boolVal('addTime', _addTimeOnTransactions);
      _cashSaleByDefault = boolVal('cashSale', _cashSaleByDefault);
      _billingNameOfContacts = boolVal('billingName', _billingNameOfContacts);
      _customersPoDetails = boolVal('customerPo', _customersPoDetails);
      _inclusiveTaxOnRate = boolVal('inclusiveTax', _inclusiveTaxOnRate);
      _displayPurchasePrice = boolVal('displayPurchase', _displayPurchasePrice);
      _showLast5SalePrice = boolVal('showLast5Sale', _showLast5SalePrice);
      _showLast5PurchasePrice = boolVal(
        'showLast5Purchase',
        _showLast5PurchasePrice,
      );
      _freeItemQty = boolVal('freeQty', _freeItemQty);
      _count = boolVal('countItems', _count);
      _transactionWiseTax = boolVal('txnTax', _transactionWiseTax);
      _transactionWiseDiscount = boolVal(
        'txnDiscount',
        _transactionWiseDiscount,
      );
      _roundOffTotal = boolVal('roundOff', _roundOffTotal);

      final bType = strVal('billingType', _billingType).toLowerCase();
      _billingType = bType == 'lite' ? 'Lite' : 'Full';

      // Prefixes
      _salePrefixController.text = strVal(
        'prefixSale',
        _salePrefixController.text,
      );
      _purchaseOrderPrefixController.text = strVal(
        'prefixPurchase',
        _purchaseOrderPrefixController.text,
      );
      _creditNotePrefixController.text = strVal(
        'prefixCredit',
        _creditNotePrefixController.text,
      );
      _saleOrderPrefixController.text = strVal(
        'prefixSaleOrder',
        _saleOrderPrefixController.text,
      );
      _estimatePrefixController.text = strVal(
        'prefixEstimate',
        _estimatePrefixController.text,
      );
      _deliveryChallanPrefixController.text = strVal(
        'prefixChallan',
        _deliveryChallanPrefixController.text,
      );
      _proformaPrefixController.text = strVal(
        'prefixProforma',
        _proformaPrefixController.text,
      );
      _paymentInPrefixController.text = strVal(
        'prefixPaymentIn',
        _paymentInPrefixController.text,
      );

      // More Transaction Features
      _ewayBillNo = boolVal('ewayBill', _ewayBillNo);
      _quickEntry = boolVal('quickEntry', _quickEntry);
      _doNotShowPreview = boolVal('noInvoicePreview', _doNotShowPreview);
      _passcodeForEditDelete = boolVal('passcodeTxn', _passcodeForEditDelete);
      _discountDuringPayments = boolVal(
        'discountPayments',
        _discountDuringPayments,
      );
      _linkPaymentsToInvoices = boolVal(
        'linkPayments',
        _linkPaymentsToInvoices,
      );
      _dueDatesTerms = boolVal('dueDates', _dueDatesTerms);
      _showProfitOnSale = boolVal('showProfitSale', _showProfitOnSale);

      // Print
      _printerType = strVal('printerType', _printerType).toUpperCase();
      _repeatHeader = boolVal('repeatHeader', _repeatHeader);
      _pageDim = strVal('paperSize', _pageDim);
      _displayTitleController.text = strVal(
        'displayTitlePrint',
        _displayTitleController.text,
      );

      // Taxes & GST
      _enableGstMode = boolVal('enableGst', _enableGstMode);
      _forceHsnMandatory = boolVal('hsnCode', _forceHsnMandatory);
      _applyReverseCharge = boolVal('reverseCharge', _applyReverseCharge);
      _showPlaceOfSupply = boolVal('placeSupply', _showPlaceOfSupply);

      // Contacts & Loyalty
      _contactGroupClustering = boolVal('partyGroup', _contactGroupClustering);
      _activeStatusBadging = boolVal('partyStatus', _activeStatusBadging);
      _loyaltyContribution = boolVal('loyalty', _loyaltyContribution);
      _enableLoyaltyPoints = boolVal(
        'loyaltyEnabled',
        boolVal('loyalty', _enableLoyaltyPoints),
      );
      _autoReminders = boolVal('payReminder', _autoReminders);
      _spendRequiredController.text = strVal(
        'loyaltyRsPer1Point',
        _spendRequiredController.text,
      );
      _pointsPerDiscountController.text = strVal(
        'loyaltyPointsPer1Rs',
        _pointsPerDiscountController.text,
      );
      _maxClaimPercentageController.text = strVal(
        'loyaltyMaxClaimPercent',
        _maxClaimPercentageController.text,
      );

      // Accounting, Payments & FIN-PRO
      _enableAccountingModule = boolVal(
        'accountingModule',
        _enableAccountingModule,
      );
      _instantUpiQr = boolVal('paymentUpi', _instantUpiQr);
      _cardPaymentSettlements = boolVal('paymentCard', _cardPaymentSettlements);
      _automatedReminders = boolVal('paymentReminders', _automatedReminders);
      _multiCurrencyLedgers = boolVal(
        'finProMultiCurrency',
        _multiCurrencyLedgers,
      );
      _aiCashflowProjections = boolVal(
        'finProAiCashflow',
        _aiCashflowProjections,
      );
      _smartAuditGstSync = boolVal('finProSmartAudit', _smartAuditGstSync);

      // Preferences, Notifications & Security
      _darkMode = boolVal('darkMode', _darkMode);
      final lang = strVal('language', 'EN-US').toUpperCase();
      if (lang.contains('HI')) {
        _language = 'HI-IN (Hindi)';
      } else if (lang.contains('TA')) {
        _language = 'TA-IN (Tamil)';
      } else {
        _language = 'EN-US (English)';
      }
      _pushNotifications = boolVal('notifications', _pushNotifications);
      _emailDigest = boolVal('emailDigest', _emailDigest);
      _publicProfile = boolVal('publicProfile', _publicProfile);
      _twoFactorAuth = boolVal('twoFactor', _twoFactorAuth);
      _dataAnalytics = boolVal('dataSharing', _dataAnalytics);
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
    _pointsPerDiscountController.dispose();
    _maxClaimPercentageController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 950;
    final isDesktop =
        !isMobile || screenWidth >= 950 || AppColors.isDesktopPlatform(context);

    if (!_showCustomization) {
      return _buildPrimarySettingsView(context, isMobile, isDesktop);
    }

    return _buildCustomizationView(context, isMobile, isDesktop);
  }

  // ═══════════════════════════════════════════════════════════════
  // PRIMARY SETTINGS VIEW (Default view matching UI images)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildPrimarySettingsView(
    BuildContext context,
    bool isMobile,
    bool isMacOS,
  ) {
    return Scaffold(
      backgroundColor: Colors.white,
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

              // 1. Preferences Section
              _buildPrimarySectionHeader(
                icon: LucideIcons.globe,
                title: 'Preferences',
              ),
              const SizedBox(height: 12),
              _buildSettingsCard(
                children: [
                  _buildSwitchRow(
                    title: 'Dark Mode',
                    subtitle: 'Use a dark theme for the application interface.',
                    value: _darkMode,
                    onChanged: (val) => setState(() => _darkMode = val),
                  ),
                  _buildDivider(),
                  _buildLanguageRow(),
                ],
              ),
              const SizedBox(height: 28),

              // 2. Notifications Section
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
                    title: 'Points per ₹1 discount',
                    subtitle: 'Number of points required to get a ₹1 discount.',
                    controller: _pointsPerDiscountController,
                    unitSuffix: 'pts',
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
              _buildDataMigrationSection(isMobile),
              const SizedBox(height: 32),

              // 6. Save Changes Button (Bottom-Right)
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: () => _saveSettings(
                    successMessage: 'Settings saved successfully!',
                  ),
                  icon: const Icon(LucideIcons.save, size: 16),
                  label: const Text(
                    'Save Changes',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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

  Widget _buildDataMigrationSection(bool isMobile) {
    const modules = <({String name, String desc, Color color})>[
      (
        name: 'Products & Inventory',
        desc:
            'Import or download your complete product catalog, stock levels, HSN codes, and pricing.',
        color: Color(0xFF059669),
      ),
      (
        name: 'Customers (CRM)',
        desc:
            'Bulk upload customer profiles, GSTINs, billing addresses, balances, and loyalty points.',
        color: Color(0xFF7C3AED),
      ),
      (
        name: 'Suppliers & Vendors',
        desc:
            'Import vendor contacts, bank/UPI details, GSTINs, and opening payable balances.',
        color: Color(0xFF0284C7),
      ),
      (
        name: 'Purchase Bills & Orders',
        desc:
            'Import historical purchase bills, purchase orders, supplier totals, and tax records.',
        color: Color(0xFF0D9488),
      ),
      (
        name: 'Sales Invoices',
        desc:
            'Import past sales invoices, GST/IRN metadata, payment modes, and due balances.',
        color: Color(0xFFDB2777),
      ),
      (
        name: 'HR & Staff Employees',
        desc:
            'Onboard your team in bulk with employee codes, roles, departments, and salary details.',
        color: Color(0xFFD97706),
      ),
    ];
    final active = modules.firstWhere(
      (m) => m.name == _selectedMigrationModule,
      orElse: () => modules.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPrimarySectionHeader(
          icon: LucideIcons.database,
          title: 'Data Migration & Bulk Import (CSV)',
        ),
        const SizedBox(height: 4),
        const Padding(
          padding: EdgeInsets.only(left: 44),
          child: Text(
            'One-time setup hub to bulk import or download backups across all business modules.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingsCard(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select Business Module',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stackVertical = constraints.maxWidth < 620;
                      final dropdown = Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: active.name,
                            isExpanded: true,
                            icon: const Icon(
                              LucideIcons.chevronDown,
                              size: 16,
                              color: Color(0xFF64748B),
                            ),
                            items: modules
                                .map(
                                  (m) => DropdownMenuItem<String>(
                                    value: m.name,
                                    child: Text(
                                      m.name,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedMigrationModule = val);
                              }
                            },
                          ),
                        ),
                      );

                      final actions = Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              AppSnackbar.show(
                                context,
                                'Downloading ${active.name} CSV template...',
                                type: SnackType.info,
                              );
                            },
                            icon: const Icon(LucideIcons.download, size: 15),
                            label: const Text(
                              'Download (CSV)',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final res = await FilePicker.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: ['csv'],
                              );
                              if (res != null &&
                                  res.files.isNotEmpty &&
                                  mounted) {
                                AppSnackbar.show(
                                  context,
                                  'Selected "${res.files.single.name}" for ${active.name} bulk import.',
                                  type: SnackType.success,
                                );
                              }
                            },
                            icon: const Icon(LucideIcons.upload, size: 15),
                            label: const Text(
                              'Bulk Import (CSV)',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: active.color,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      );

                      if (stackVertical) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            dropdown,
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [actions],
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: dropdown),
                          const SizedBox(width: 14),
                          actions,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    active.desc,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPrimaryHeader(bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Settings',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
              ),
              _buildCustomizationButton(),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Manage your application preferences and system configurations.',
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
                letterSpacing: -0.5,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Manage your application preferences and system configurations.',
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          ],
        ),
        _buildCustomizationButton(),
      ],
    );
  }

  Widget _buildCustomizationButton() {
    return OutlinedButton.icon(
      onPressed: () {
        setState(() {
          _showCustomization = true;
        });
        _fetchProfile();
      },
      icon: const Icon(
        LucideIcons.slidersHorizontal,
        size: 15,
        color: Color(0xFF334155),
      ),
      label: const Text(
        'Customization',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Color(0xFF1E293B),
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E293B),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  Widget _buildPrimarySectionHeader({
    required IconData icon,
    required String title,
  }) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xFFE0F2FE),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: const Color(0xFF0284C7)),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsCard({required List<Widget> children}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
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
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeColor: Colors.white,
            activeTrackColor: const Color(0xFF166534),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFCBD5E1),
            trackOutlineColor: MaterialStateProperty.all(Colors.transparent),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Language',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'System localization language',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _language,
                isDense: true,
                icon: const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(
                    LucideIcons.chevronDown,
                    size: 14,
                    color: Color(0xFF64748B),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'EN-US (English)',
                    child: Text(
                      'EN-US (English)',
                      style: TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'HI-IN (Hindi)',
                    child: Text(
                      'HI-IN (Hindi)',
                      style: TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'TA-IN (Tamil)',
                    child: Text(
                      'TA-IN (Tamil)',
                      style: TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                    ),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _language = val);
                  }
                },
              ),
            ),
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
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
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: TextField(
                  controller: controller,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1E293B),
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
    return const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9));
  }

  // ═══════════════════════════════════════════════════════════════
  // ADVANCED CUSTOMIZATION ENGINE VIEW (Existing full settings)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildCustomizationView(
    BuildContext context,
    bool isMobile,
    bool isMacOS,
  ) {
    return Scaffold(
      backgroundColor: isMacOS ? const Color(0xFFF8F9FB) : Colors.white,
      body: SafeArea(
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverToBoxAdapter(
                child: isMacOS
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildMacOsBentoHero(isMobile),
                      )
                    : Container(
                        color: Colors.white,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    LucideIcons.arrowLeft,
                                    color: AppColors.darkText,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _showCustomization = false;
                                    });
                                  },
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Advanced Engine Configuration',
                                        style: TextStyle(
                                          color: AppColors.darkText,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        'Manage dynamic deployment switches and metadata',
                                        style: TextStyle(
                                          color: AppColors.secondaryText,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 40,
                              child: ElevatedButton.icon(
                                onPressed: _isSaving
                                    ? null
                                    : () => _saveSettings(
                                        successMessage:
                                            'Deployment successful! System preferences updated globally.',
                                      ),
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(LucideIcons.rocket, size: 16),
                                label: Text(
                                  _isSaving
                                      ? 'DEPLOYING...'
                                      : 'DEPLOY CONFIGURATION',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryGreen,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverAppBarDelegate(
                  TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 20),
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
                      Tab(text: 'PLD'),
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
              _buildBetaClubTab(),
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
          value: _enableGstMode ? 'Active' : 'Disabled',
          icon: LucideIcons.shieldCheck,
          accentColor: const Color(0xFF166534),
        ),
        MacOsBentoHeroChip(
          label: 'Print Profile',
          value: _pageDim,
          icon: LucideIcons.printer,
          accentColor: const Color(0xFF2563EB),
        ),
        MacOsBentoHeroChip(
          label: 'Billing Style',
          value: '$_billingType Mode',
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
          ElevatedButton.icon(
            onPressed: _isSaving
                ? null
                : () => _saveSettings(
                    successMessage:
                        'Deployment successful! System preferences updated globally.',
                  ),
            icon: _isSaving
                ? const SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(LucideIcons.rocket, size: 13),
            label: Text(
              _isSaving ? 'Deploying...' : 'Deploy Config',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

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
                  _billingType = v ?? 'Lite';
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
                  _billingType = v ?? 'Full';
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
                _buildPreferencesSection(),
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
                      const SizedBox(height: 16),
                      _buildPreferencesSection(),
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
                      _reverseGoodsLogic = v ?? false;
                    });
                  },
                ),
                SettingsCheckbox(
                  label: 'Display Amount',
                  value: _displayAmount,
                  onChanged: (v) {
                    setState(() {
                      _displayAmount = v ?? false;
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

  Widget _buildPreferencesSection() {
    return SettingsSectionCard(
      title: 'Preferences',
      icon: const Icon(
        LucideIcons.globe,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Dark Mode',
            subtitle: 'Use a dark theme for the application interface.',
            value: _darkMode,
            onChanged: (v) {
              setState(() {
                _darkMode = v;
              });
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),
          SettingsDropdown(
            label: 'Language',
            items: const ['English (US)', 'Hindi', 'Marathi', 'Kannada'],
            value:
                const [
                  'English (US)',
                  'Hindi',
                  'Marathi',
                  'Kannada',
                ].contains(_language)
                ? _language
                : 'English (US)',
            onChanged: (v) {
              setState(() {
                _language = v ?? 'English (US)';
              });
            },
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
                  hint: 'E.g. 27AAAAA0000A1Z5',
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
                  hint: 'dd-mm-yyyy',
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
                      _businessVertical = v ?? 'Retail';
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
                      _businessCategory = v ?? 'Grocery';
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
                    final resolvedState = states.firstWhere(
                      (s) =>
                          s == _stateRegistered ||
                          s.toLowerCase().endsWith(
                            _stateRegistered.toLowerCase(),
                          ),
                      orElse: () => '27 - Maharashtra',
                    );
                    return SettingsDropdown(
                      label: 'State Registered',
                      items: states,
                      value: resolvedState,
                      onChanged: (v) {
                        setState(() {
                          _stateRegistered = v ?? '27 - Maharashtra';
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

  Future<String?> _xFileToDataUrl(XFile pickedFile) async {
    final bytes = await pickedFile.readAsBytes();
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
        setState(() {
          _logoPath = dataUrl ?? pickedFile.path;
        });

        if (mounted) {
          AppSnackbar.show(
            context,
            "Logo selected! Tap Deploy Configuration to save.",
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
        setState(() {
          _signaturePath = dataUrl ?? pickedFile.path;
        });

        if (mounted) {
          AppSnackbar.show(
            context,
            "Signature selected! Tap Deploy Configuration to save.",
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
          _buildViewportPreviewSection(),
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
                      items: ['A4 Size', 'A5 Size', '3 Inch', '2 Inch'].map((
                        String item,
                      ) {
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
                          _pageDim = v ?? 'A4 Size';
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

  Widget _buildViewportPreviewSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(LucideIcons.scanEye, size: 18, color: AppColors.purpleAccent),
            SizedBox(width: 8),
            Text(
              'VIEWPORT PREVIEW',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.darkText,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          height: 180,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.tableBorder),
          ),
          child: Stack(
            children: [
              Center(
                child: Container(
                  width: 140,
                  height: 100,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _displayTitleController.text,
                              style: const TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Text(
                            'INV-001',
                            style: TextStyle(
                              fontSize: 6,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 4,
                        width: double.infinity,
                        color: const Color(0xFFE2E8F0),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: 4,
                        width: 80,
                        color: const Color(0xFFE2E8F0),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: 4,
                        width: 100,
                        color: const Color(0xFFE2E8F0),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    'ACTIVE DIMENSION: ${_pageDim.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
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
                        value: _loyaltyContribution,
                        onChanged: (v) =>
                            setState(() => _loyaltyContribution = v),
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
                              value: _loyaltyContribution,
                              onChanged: (v) =>
                                  setState(() => _loyaltyContribution = v),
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

  Widget _buildPaymentTab() {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        children: [
          if (isMobile)
            Column(
              children: [
                _buildPaymentIntegrationRules(),
                const SizedBox(height: 16),
                _buildRealtimePaymentPreview(),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: _buildPaymentIntegrationRules()),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: _buildRealtimePaymentPreview()),
              ],
            ),
          const SizedBox(height: 32),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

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

  Widget _buildRealtimePaymentPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(LucideIcons.scanEye, size: 18, color: AppColors.blue),
            SizedBox(width: 8),
            Text(
              'REALTIME PAYMENT PREVIEW',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.darkText,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.tableBorder),
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.blue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MERCHANT ACCOUNT',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'ravikumarlaptop',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Icon(LucideIcons.nfc, color: Colors.white, size: 20),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Center(
                      child: Column(
                        children: [
                          Text(
                            'AMOUNT DUE',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '₹ 5,249.00',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Image.network(
                              'https://api.qrserver.com/v1/create-qr-code/?size=100x100&data=UPIDemo',
                              width: 100,
                              height: 100,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(
                                    LucideIcons.qrCode,
                                    size: 100,
                                    color: AppColors.darkText,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'BHIM UPI SECURED',
                              style: TextStyle(
                                color: AppColors.primaryGreen,
                                fontSize: 7,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Colors.white54,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'VISA/MC Card',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryGreen,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Auto SMS Reminders',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFinProTab() {
    final isMobile = MediaQuery.of(context).size.width < 640;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 12 : 20,
        isMobile ? 12 : 20,
        isMobile ? 12 : 20,
        isMobile ? 96 : 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Blue Verification Required Banner
          Container(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF93C5FD)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stackVertical = constraints.maxWidth < 680;
                final infoRow = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.award,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1D4ED8),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'VERIFICATION REQUIRED',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Chartered Accountant (ICAI) Credential Gate',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'FIN-PRO is exclusively accessible to certified Chartered Accountants with an active Certificate of Practice (COP). Only verified CA professionals can access this suite.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF475569),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final verifyBtn = ElevatedButton.icon(
                  onPressed: _openIcaiVerificationDialog,
                  icon: const Icon(LucideIcons.shieldCheck, size: 15),
                  label: const Text(
                    'Verify ICAI Credentials',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                );

                if (stackVertical) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [infoRow, const SizedBox(height: 14), verifyBtn],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: infoRow),
                    const SizedBox(width: 16),
                    verifyBtn,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 18),

          // Bottom Locked Card
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 20 : 32,
              vertical: isMobile ? 36 : 52,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.lock,
                    size: 24,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'FIN-PRO Dashboard & Subscription Locked',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: const Text(
                    'To access FIN-PRO subscriptions and open the auditor dashboard, you must first verify your ICAI registration credentials above.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF64748B),
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _openIcaiVerificationDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Verify ICAI Credentials Now',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ).animate().fadeIn(duration: 300.ms),
    );
  }

  void _openIcaiVerificationDialog() {
    final membershipCtrl = TextEditingController();
    final copCtrl = TextEditingController();
    final firmCtrl = TextEditingController();
    bool isSubmitting = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (ctx) => Consumer(
        builder: (context, ref, _) => StatefulBuilder(
          builder: (context, setModalState) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Verify ICAI Credentials',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter your 6-digit ICAI Membership Number and Certificate of Practice (COP) details to unlock FIN-PRO.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: membershipCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ICAI Membership Number *',
                      hintText: 'e.g. 123456',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: copCtrl,
                    decoration: const InputDecoration(
                      labelText: 'COP Number (Optional)',
                      hintText: 'e.g. COP-998877',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: firmCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Firm Name (Optional)',
                      hintText: 'e.g. Associates & Co.',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final mem = membershipCtrl.text.trim();
                        if (mem.isEmpty) {
                          setModalState(
                            () => errorMsg =
                                'ICAI Membership Number is required.',
                          );
                          return;
                        }
                        setModalState(() {
                          isSubmitting = true;
                          errorMsg = null;
                        });
                        try {
                          final acct = ref.read(activeAccountProvider);
                          await ref
                              .read(caRepositoryProvider)
                              .submitIcaiVerification(
                                payload: {
                                  'membership_number': mem,
                                  if (copCtrl.text.trim().isNotEmpty)
                                    'cop_number': copCtrl.text.trim(),
                                  if (firmCtrl.text.trim().isNotEmpty)
                                    'firm_name': firmCtrl.text.trim(),
                                },
                                accountEmail: acct.email,
                              );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'ICAI verification submitted successfully.',
                                ),
                                backgroundColor: Color(0xFF166534),
                              ),
                            );
                          }
                        } catch (e) {
                          setModalState(() {
                            isSubmitting = false;
                            errorMsg = e.toString();
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  isSubmitting ? 'Submitting...' : 'Submit Verification',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFinProVisibilitySection() {
    return SettingsSectionCard(
      title: 'Top Navigation Bar Display',
      icon: const Icon(
        LucideIcons.layoutPanelTop,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Consumer(
        builder: (context, ref, _) {
          final isVisible = ref.watch(finProTopButtonVisibleProvider);
          return SettingsSwitchTile(
            title: 'FIN-PRO Visible / ON',
            subtitle:
                'Show the FIN-PRO button in the top right navigation bar. When switched off, the button will be hidden.',
            value: isVisible,
            onChanged: (val) {
              ref.read(finProTopButtonVisibleProvider.notifier).state = val;
            },
          );
        },
      ),
    );
  }

  Widget _buildProfessionalLedgerSection() {
    return SettingsSectionCard(
      title: 'Professional Ledger & AI Analytics',
      icon: const Icon(
        LucideIcons.sparkles,
        size: 18,
        color: AppColors.primaryGreen,
      ),
      child: Column(
        children: [
          SettingsSwitchTile(
            title: 'Multi-Currency Ledgers',
            subtitle:
                'Enable cross-border entries with real-time currency conversions and daily forex adjustments.',
            value: _multiCurrencyLedgers,
            onChanged: (v) => setState(() => _multiCurrencyLedgers = v),
          ),
          const Divider(height: 24, color: AppColors.border),
          SettingsSwitchTile(
            title: 'AI Predictive Cashflow Projections',
            subtitle:
                'Activate self-learning neural engines to forecast cash runways, collections, and burn rates.',
            value: _aiCashflowProjections,
            onChanged: (v) => setState(() => _aiCashflowProjections = v),
          ),
          const Divider(height: 24, color: AppColors.border),
          SettingsSwitchTile(
            title: 'Smart Audit Trail GST Sync',
            subtitle:
                'Maintain a cryptographically hashed log of every invoice action with instant tax node parity.',
            value: _smartAuditGstSync,
            onChanged: (v) => setState(() => _smartAuditGstSync = v),
          ),
        ],
      ),
    );
  }

  Widget _buildFinProPlatinumSuiteCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(LucideIcons.crown, size: 18, color: Color(0xFFFFD700)),
            SizedBox(width: 8),
            Text(
              'FIN-PRO PLATINUM SUITE',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.darkText,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1E1E2C), Color(0xFF111119)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ENTERPRISE LAYER',
                              style: TextStyle(
                                color: Colors.white38,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Text(
                                  'FIN-PRO',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFFF2D55,
                                    ).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: const Color(
                                        0xFFFF2D55,
                                      ).withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: const Text(
                                    'ACTIVE',
                                    style: TextStyle(
                                      color: Color(0xFFFF2D55),
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Icon(
                          LucideIcons.zap,
                          color: Color(0xFFFFD700),
                          size: 24,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildFinProStatusItem(
                      LucideIcons.globe,
                      'Multi-Currency Ledger',
                      'LOCAL CURRENCY ONLY',
                      Colors.white38,
                    ),
                    const SizedBox(height: 12),
                    _buildFinProStatusItem(
                      LucideIcons.brainCircuit,
                      'AI Cashflow Engine',
                      'PREDICTIVE ANALYSIS UP',
                      const Color(0xFF4CD964),
                    ),
                    const SizedBox(height: 12),
                    _buildFinProStatusItem(
                      LucideIcons.shieldCheck,
                      'Hashed GST Node Sync',
                      'OFFLINE',
                      Colors.white24,
                    ),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AI RUNAWAY PROJECTION (30 DAYS)',
                      style: TextStyle(
                        color: Colors.blueAccent,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Text(
                          '₹ 14.8L Safe Reserve',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '+8.4% growth forecasted',
                            style: TextStyle(
                              color: const Color(
                                0xFF4CD964,
                              ).withValues(alpha: 0.8),
                              fontSize: 9,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFinProStatusItem(
    IconData icon,
    String label,
    String status,
    Color statusColor,
  ) {
    return Row(
      children: [
        Icon(icon, color: Colors.white38, size: 14),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          status,
          style: TextStyle(
            color: statusColor,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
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
                            width: 200,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                AppSnackbar.show(
                                  context,
                                  "Application received! We'll notify you once your Partner launch Desk registration is verified.",
                                  type: SnackType.success,
                                );
                              },
                              icon: const Icon(
                                LucideIcons.partyPopper,
                                size: 18,
                              ),
                              label: const Text(
                                'APPLY FOR ACCESS',
                                style: TextStyle(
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
    return Container(color: Colors.white, child: _tabBar);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}
