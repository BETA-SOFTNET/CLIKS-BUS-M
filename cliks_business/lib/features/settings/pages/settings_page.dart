import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../core/network/cliks_auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/account_provider.dart';
import '../../billing/audit_center/providers/ca_state_provider.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../data/business_settings_repository.dart';
import '../widgets/settings_form_widgets.dart';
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

class _SettingsEditor extends StatefulWidget {
  const _SettingsEditor({super.key, required this.repository});

  final BusinessSettingsRepository repository;

  @override
  State<_SettingsEditor> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsEditor>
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

  // FIN-PRO State
  bool? _multiCurrencyLedgers;
  bool? _aiCashflowProjections;
  bool? _smartAuditGstSync;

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
  final TextEditingController _pointsPerDiscountController =
      TextEditingController();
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

  static const _languages = {
    'EN-US': 'EN-US (English)',
    'HI-IN': 'HI-IN (Hindi)',
    'TA-IN': 'TA-IN (Tamil)',
    'TE-IN': 'TE-IN (Telugu)',
    'MR-IN': 'MR-IN (Marathi)',
    'GU-IN': 'GU-IN (Gujarati)',
  };
  static const _paperSizes = [
    'A4 Size',
    'Letter',
    'Legal',
    '2 Inch (Thermal)',
    '3 Inch (Thermal)',
    '4 Inch (Thermal)',
  ];
  static const _loyaltyNumbers = {
    'loyaltyRsPer1Point',
    'loyaltyPointsPer1Rs',
    'loyaltyMaxClaimPercent',
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 10, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final data = await widget.repository.load();
      if (!mounted) return;
      _applySettingsData(data);
      setState(() {
        _baseline = _formValues();
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = _errorMessage(error));
    }
  }

  String _errorMessage(Object error) =>
      error is CliksAuthException ? error.message : error.toString();

  Future<void> _saveSettings({required String successMessage}) async {
    final baseline = _baseline;
    if (baseline == null || _isSaving) return;
    FocusScope.of(context).unfocus();

    try {
      final values = _formValues();
      final changes = <String, dynamic>{
        for (final field in values.entries)
          if (baseline[field.key] != field.value) field.key: field.value,
      };
      if (changes.isEmpty) return;
      if (changes.containsKey('loyaltyEnabled')) {
        changes['loyalty'] = changes['loyaltyEnabled'];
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
            (key == 'loyaltyMaxClaimPercent' && number > 100)) {
          throw const FormatException(
            'Enter valid loyalty amounts and a claim percentage from 0 to 100.',
          );
        }
        changes[key] = number;
      }

      setState(() => _isSaving = true);
      final saved = await widget.repository.save(changes);
      if (!mounted) return;
      _applySettingsData(saved);
      _baseline = _formValues();
      AppSnackbar.show(context, successMessage, type: SnackType.success);
    } catch (error) {
      if (!mounted) return;
      AppSnackbar.show(context, _errorMessage(error), type: SnackType.error);
    } finally {
      if (mounted && _isSaving) setState(() => _isSaving = false);
    }
  }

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
    'loyaltyPointsPer1Rs': _pointsPerDiscountController.text.trim(),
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
    'finProMultiCurrency': _multiCurrencyLedgers,
    'finProAiCashflow': _aiCashflowProjections,
    'finProSmartAudit': _smartAuditGstSync,
    'betaClubApplied': _betaClubApplied,
  };

  void _applySettingsData(Map<String, dynamic> data) {
    if (!mounted) return;

    bool? boolVal(String key) {
      final v = data[key];
      if (v is bool) return v;
      if (v is num) return v != 0;
      if (v is String) {
        switch (v.toLowerCase()) {
          case 'true':
          case '1':
            return true;
          case 'false':
          case '0':
            return false;
        }
      }
      return null;
    }

    setState(() {
      // Org Profile
      _businessNameController.text = data['companyName']?.toString() ?? '';
      _phoneNumberController.text = data['phone']?.toString() ?? '';
      _gstinController.text = data['gstinRef']?.toString() ?? '';
      _emailController.text = data['email']?.toString() ?? '';
      _booksDateController.text = data['booksBeginDate']?.toString() ?? '';
      _businessVertical = data['businessVerticalType']?.toString();
      _businessCategory = data['businessCategory']?.toString();
      _stateRegistered = data['stateRegistered']?.toString();
      _pincodeController.text = data['pincode']?.toString() ?? '';
      _addressController.text = data['registeredAddress']?.toString() ?? '';
      _logoPath = data['logoUrl']?.toString();
      _signaturePath = data['signatureUrl']?.toString();

      // General
      _securityPasscode = boolVal('passcode');
      _preventNegativeInventory = boolVal('negativeStock');
      _lockContactGeneration = boolVal('blockParties');
      _activateDeliveryChallans = boolVal('deliveryChallan');
      _godownLinks = boolVal('godown');
      _autoBackup = boolVal('autoBackup');
      _auditTrail = boolVal('auditTrail');
      _reverseGoodsLogic = boolVal('reverseGoodsLogic');
      _displayAmount = boolVal('displayAmountChallan');

      // Transaction & Items
      _invoiceBillNo = boolVal('invoiceBillNo');
      _addTimeOnTransactions = boolVal('addTime');
      _cashSaleByDefault = boolVal('cashSale');
      _billingNameOfContacts = boolVal('billingName');
      _customersPoDetails = boolVal('customerPo');
      _inclusiveTaxOnRate = boolVal('inclusiveTax');
      _displayPurchasePrice = boolVal('displayPurchase');
      _showLast5SalePrice = boolVal('showLast5Sale');
      _showLast5PurchasePrice = boolVal('showLast5Purchase');
      _freeItemQty = boolVal('freeQty');
      _count = boolVal('countItems');
      _transactionWiseTax = boolVal('txnTax');
      _transactionWiseDiscount = boolVal('txnDiscount');
      _roundOffTotal = boolVal('roundOff');

      final billingType = data['billingType']?.toString();
      _billingType = switch (billingType?.toLowerCase()) {
        'lite' => 'Lite',
        'full' => 'Full',
        _ => billingType,
      };

      // Prefixes
      _salePrefixController.text = data['prefixSale']?.toString() ?? '';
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

      // More Transaction Features
      _ewayBillNo = boolVal('ewayBill');
      _quickEntry = boolVal('quickEntry');
      _doNotShowPreview = boolVal('noInvoicePreview');
      _passcodeForEditDelete = boolVal('passcodeTxn');
      _discountDuringPayments = boolVal('discountPayments');
      _linkPaymentsToInvoices = boolVal('linkPayments');
      _dueDatesTerms = boolVal('dueDates');
      _showProfitOnSale = boolVal('showProfitSale');

      // Print
      _printerType = data['printerType']?.toString().toUpperCase();
      _repeatHeader = boolVal('repeatHeader');
      _pageDim = data['paperSize']?.toString();
      _displayTitleController.text =
          data['displayTitlePrint']?.toString() ?? '';

      // Taxes & GST
      _enableGstMode = boolVal('enableGst');
      _forceHsnMandatory = boolVal('hsnCode');
      _applyReverseCharge = boolVal('reverseCharge');
      _showPlaceOfSupply = boolVal('placeSupply');

      // Contacts & Loyalty
      _contactGroupClustering = boolVal('partyGroup');
      _activeStatusBadging = boolVal('partyStatus');
      _enableLoyaltyPoints = boolVal('loyaltyEnabled') ?? boolVal('loyalty');
      _autoReminders = boolVal('payReminder');
      _spendRequiredController.text =
          data['loyaltyRsPer1Point']?.toString() ?? '';
      _pointsPerDiscountController.text =
          data['loyaltyPointsPer1Rs']?.toString() ?? '';
      _maxClaimPercentageController.text =
          data['loyaltyMaxClaimPercent']?.toString() ?? '';

      // Accounting, Payments & FIN-PRO
      _enableAccountingModule = boolVal('accountingModule');
      _instantUpiQr = boolVal('paymentUpi');
      _cardPaymentSettlements = boolVal('paymentCard');
      _automatedReminders = boolVal('paymentReminders');
      _multiCurrencyLedgers = boolVal('finProMultiCurrency');
      _aiCashflowProjections = boolVal('finProAiCashflow');
      _smartAuditGstSync = boolVal('finProSmartAudit');

      // Preferences, Notifications & Security
      _darkMode = boolVal('darkMode');
      _language = data['language']?.toString();
      _betaClubApplied = boolVal('betaClubApplied');
      _pushNotifications = boolVal('notifications');
      _emailDigest = boolVal('emailDigest');
      _publicProfile = boolVal('publicProfile');
      _twoFactorAuth = boolVal('twoFactor');
      _dataAnalytics = boolVal('dataSharing');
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
    final isDesktop = !isMobile;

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
          ? _buildCustomizationView(context, isMobile, isDesktop)
          : _buildPrimarySettingsView(context, isMobile, isDesktop),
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

  Widget _buildPrimaryHeader(bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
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
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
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
    required bool? value,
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
                if (value == null) const Text('Unset'),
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
            value: value ?? false,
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

  Widget _buildLanguageRow() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    child: _buildLanguageDropdown(),
  );

  Widget _buildLanguageDropdown() => SettingsDropdown(
    label: 'Language',
    items: _languages.keys.toList(),
    itemLabel: (code) => _languages[code] ?? code,
    value: _language,
    onChanged: (value) => setState(() => _language = value),
  );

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
      appBar: isMobile
          ? AppBar(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              toolbarHeight: 72,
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
                      Tab(text: 'FIN-PRO'),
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
              _buildFinProTab(),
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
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
          _buildLanguageDropdown(),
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
                  value: _businessVertical,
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
                  value: _businessCategory,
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
        if (!mounted || _isSaving) return;
        setState(() {
          _signaturePath = dataUrl;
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

  Widget _buildFinProTab() => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
    child: Column(
      children: [
        _buildFinProVisibilitySection(),
        const SizedBox(height: 16),
        _buildProfessionalLedgerSection(),
        TextButton(
          onPressed: _openIcaiVerificationDialog,
          child: const Text('Verify ICAI credentials'),
        ),
      ],
    ),
  );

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
                              onPressed: _betaClubApplied == true
                                  ? null
                                  : () async {
                                      setState(() => _betaClubApplied = true);
                                      await _saveSettings(
                                        successMessage: 'Application saved.',
                                      );
                                      if (mounted &&
                                          _baseline?['betaClubApplied'] !=
                                              true) {
                                        setState(
                                          () => _betaClubApplied =
                                              _baseline?['betaClubApplied']
                                                  as bool?,
                                        );
                                      }
                                    },
                              icon: const Icon(
                                LucideIcons.partyPopper,
                                size: 18,
                              ),
                              label: Text(
                                _betaClubApplied == true
                                    ? 'APPLICATION UNDER BOARD REVIEW'
                                    : 'APPLY FOR ACCESS',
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
