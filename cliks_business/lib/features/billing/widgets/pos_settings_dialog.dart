import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';

class PosSystemSettings {
  final bool showInternalPosPictures;
  final bool showKioskPictures;
  final String printerWidth;
  final bool showItemizedGst;
  final bool showLoyaltyPoints;
  final bool showCreditDueBalance;
  final bool allowCreditSales;
  final bool kioskModeEnabled;
  final String kioskStoreTitle;
  final String kioskSubtitle;
  final String kioskEmoji;
  final Color kioskHeaderColor;
  final Color kioskAccentColor;

  const PosSystemSettings({
    this.showInternalPosPictures = false,
    this.showKioskPictures = true,
    this.printerWidth = '2" (58mm)',
    this.showItemizedGst = true,
    this.showLoyaltyPoints = true,
    this.showCreditDueBalance = false,
    this.allowCreditSales = true,
    this.kioskModeEnabled = false,
    this.kioskStoreTitle = '',
    this.kioskSubtitle =
        'Browse our collection, add items to cart, and place your order directly',
    this.kioskEmoji = '🛍️',
    this.kioskHeaderColor = const Color(0xFF0F172A),
    this.kioskAccentColor = const Color(0xFF2563EB),
  });

  PosSystemSettings copyWith({
    bool? showInternalPosPictures,
    bool? showKioskPictures,
    String? printerWidth,
    bool? showItemizedGst,
    bool? showLoyaltyPoints,
    bool? showCreditDueBalance,
    bool? allowCreditSales,
    bool? kioskModeEnabled,
    String? kioskStoreTitle,
    String? kioskSubtitle,
    String? kioskEmoji,
    Color? kioskHeaderColor,
    Color? kioskAccentColor,
  }) {
    return PosSystemSettings(
      showInternalPosPictures:
          showInternalPosPictures ?? this.showInternalPosPictures,
      showKioskPictures: showKioskPictures ?? this.showKioskPictures,
      printerWidth: printerWidth ?? this.printerWidth,
      showItemizedGst: showItemizedGst ?? this.showItemizedGst,
      showLoyaltyPoints: showLoyaltyPoints ?? this.showLoyaltyPoints,
      showCreditDueBalance: showCreditDueBalance ?? this.showCreditDueBalance,
      allowCreditSales: allowCreditSales ?? this.allowCreditSales,
      kioskModeEnabled: kioskModeEnabled ?? this.kioskModeEnabled,
      kioskStoreTitle: kioskStoreTitle ?? this.kioskStoreTitle,
      kioskSubtitle: kioskSubtitle ?? this.kioskSubtitle,
      kioskEmoji: kioskEmoji ?? this.kioskEmoji,
      kioskHeaderColor: kioskHeaderColor ?? this.kioskHeaderColor,
      kioskAccentColor: kioskAccentColor ?? this.kioskAccentColor,
    );
  }
}

class PosSystemSettingsDialog extends StatefulWidget {
  final PosSystemSettings initialSettings;
  final ValueChanged<PosSystemSettings> onSave;

  const PosSystemSettingsDialog({
    super.key,
    required this.initialSettings,
    required this.onSave,
  });

  @override
  State<PosSystemSettingsDialog> createState() =>
      _PosSystemSettingsDialogState();
}

class _PosSystemSettingsDialogState extends State<PosSystemSettingsDialog> {
  int _activeTab = 0;
  int _kioskSubTab = 0;

  late PosSystemSettings _draft;
  late final TextEditingController _storeNameCtrl;
  late final TextEditingController _subtitleCtrl;

  static const List<String> _emojis = [
    '🛍️',
    '🍽️',
    '🛒',
    '☕',
    '🍕',
    '🧋',
    '📱',
    '🌿',
    '✨',
    '⚡',
    '🥐',
    '🧁',
  ];

  static const List<MapEntry<String, Color>> _headerColors = [
    MapEntry('Dark Slate', Color(0xFF0F172A)),
    MapEntry('Midnight', Color(0xFF1E1B4B)),
    MapEntry('Royal Blue', Color(0xFF1D4ED8)),
    MapEntry('Forest Emerald', Color(0xFF065F46)),
    MapEntry('Deep Violet', Color(0xFF5B21B6)),
    MapEntry('Berry Crimson', Color(0xFF9F1239)),
    MapEntry('Espresso', Color(0xFF451A03)),
    MapEntry('Charcoal', Color(0xFF1F2937)),
  ];

  static const List<MapEntry<String, Color>> _accentColors = [
    MapEntry('Vibrant Blue', Color(0xFF2563EB)),
    MapEntry('Emerald Green', Color(0xFF10B981)),
    MapEntry('Purple Violet', Color(0xFF7C3AED)),
    MapEntry('Radiant Amber', Color(0xFFF59E0B)),
    MapEntry('Crimson Rose', Color(0xFFE11D48)),
    MapEntry('Cyan Ocean', Color(0xFF0891B2)),
    MapEntry('Hot Pink', Color(0xFFEC4899)),
  ];

  @override
  void initState() {
    super.initState();
    _draft = widget.initialSettings;
    _storeNameCtrl = TextEditingController(text: _draft.kioskStoreTitle);
    _subtitleCtrl = TextEditingController(text: _draft.kioskSubtitle);
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _subtitleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.88;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Container(
          width: 660,
          constraints: BoxConstraints(maxWidth: 680, maxHeight: maxH),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 18, 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Icon(
                          LucideIcons.settings,
                          size: 18,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'POS System Settings',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppColors.isDesktopPlatform(context)
                                ? 'Configure receipt printing, store credit rules, and in-store self-order kiosk'
                                : 'Configure receipt printing and store credit rules',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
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
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),

              // 4 Navigation Tabs
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      _buildTab(0, LucideIcons.image, 'Picture & Display'),
                      _buildTab(1, LucideIcons.printer, 'Receipt & Print'),
                      _buildTab(2, LucideIcons.creditCard, 'Credit & Khata'),
                      if (AppColors.isDesktopPlatform(context))
                        _buildTab(3, LucideIcons.monitor, 'Customer View (Kiosk)'),
                    ],
                  ),
                ),
              ),

              // Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_activeTab == 0) _buildPictureDisplayTab(),
                      if (_activeTab == 1) _buildReceiptPrintTab(),
                      if (_activeTab == 2) _buildCreditKhataTab(),
                      if (_activeTab == 3 && AppColors.isDesktopPlatform(context))
                        _buildKioskTab(),
                    ],
                  ),
                ),
              ),

              // Footer
              Builder(
                builder: (context) {
                  final isMobile = MediaQuery.sizeOf(context).width < 600;
                  final closeBtn = OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF334155),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      backgroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: isMobile ? 12 : 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: const Text(
                      'Close',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                  final saveBtn = ElevatedButton.icon(
                    onPressed: () {
                      widget.onSave(
                        _draft.copyWith(
                          kioskStoreTitle: _storeNameCtrl.text.trim(),
                          kioskSubtitle: _subtitleCtrl.text.trim(),
                        ),
                      );
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(LucideIcons.check, size: 14),
                    label: const Text(
                      'Save Settings',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: isMobile ? 12 : 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  );

                  return Container(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 16 : 22,
                      12,
                      isMobile ? 16 : 22,
                      16,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFAFAFA),
                      border: Border(
                        top: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: isMobile
                        ? Row(
                            children: [
                              Expanded(child: closeBtn),
                              const SizedBox(width: 10),
                              Expanded(child: saveBtn),
                            ],
                          )
                        : Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Review your configuration and click Save Settings below',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              closeBtn,
                              const SizedBox(width: 10),
                              saveBtn,
                            ],
                          ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTab(int index, IconData icon, String title) {
    final active = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? const Color(0xFF2563EB) : Colors.transparent,
              width: 2.2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: active ? const Color(0xFF2563EB) : const Color(0xFF64748B)),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? const Color(0xFF0F172A) : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── TAB 0: PICTURE & DISPLAY (Image 2) ───
  Widget _buildPictureDisplayTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFA7F3D0)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF065F46),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(LucideIcons.image, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Product Picture Display Options',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Enable or disable visual product pictures on cards. Configurable independently for Internal POS (Cashier Counter) and Customer Kiosk.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF047857)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _toggleCard(
          icon: LucideIcons.store,
          iconBg: const Color(0xFFEFF6FF),
          iconColor: const Color(0xFF2563EB),
          title: 'Show Product Pictures in Internal POS',
          badge: 'CASHIER TERMINAL',
          badgeBg: const Color(0xFFEFF6FF),
          badgeColor: const Color(0xFF2563EB),
          subtitle: 'When enabled, every product card in the cashier billing catalog displays its photo thumbnail. Turn off for a compact, text-focused fast view.',
          value: _draft.showInternalPosPictures,
          onChanged: (v) => setState(() => _draft = _draft.copyWith(showInternalPosPictures: v)),
        ),
        if (AppColors.isDesktopPlatform(context)) ...[
          const SizedBox(height: 12),
          _toggleCard(
            icon: LucideIcons.monitor,
            iconBg: const Color(0xFFF5F3FF),
            iconColor: const Color(0xFF7C3AED),
            title: 'Show Product Pictures in Customer Kiosk',
            badge: 'CUSTOMER KIOSK',
            badgeBg: const Color(0xFFF5F3FF),
            badgeColor: const Color(0xFF7C3AED),
            subtitle: 'When enabled, self-ordering customer devices display rich product imagery. Turn off to reduce customer screen bandwidth or use a text-only menu.',
            value: _draft.showKioskPictures,
            activeTrackColor: const Color(0xFF7C3AED),
            onChanged: (v) => setState(() => _draft = _draft.copyWith(showKioskPictures: v)),
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ACTIVE STATUS SUMMARY', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B))),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          const Text('Internal POS Cards', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                          const SizedBox(height: 3),
                          Text(
                            _draft.showInternalPosPictures ? 'Pictures Visible' : 'Compact (Text Only)',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          const Text('Customer Kiosk Cards', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                          const SizedBox(height: 3),
                          Text(
                            _draft.showKioskPictures ? 'Pictures Visible' : 'Compact (Text Only)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _draft.showKioskPictures ? const Color(0xFF059669) : const Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _toggleCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String badge,
    required Color badgeBg,
    required Color badgeColor,
    required String subtitle,
    required bool value,
    Color activeTrackColor = const Color(0xFF2563EB),
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(4)),
                      child: Text(badge, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: badgeColor)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeTrackColor: activeTrackColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // ─── TAB 1: RECEIPT & PRINT (Image 3) ───
  Widget _buildReceiptPrintTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Thermal Receipt Printer Paper Width:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
        const SizedBox(height: 10),
        Row(
          children: [
            _printerOption('2" (58mm)', '2 Inch (58mm)', 'Compact / Mobile Bluetooth & Mini Thermal'),
            const SizedBox(width: 10),
            _printerOption('3" (80mm)', '3 Inch (80mm)', 'Standard Countertop POS (Recommended)'),
            const SizedBox(width: 10),
            _printerOption('4" (100mm)', '4 Inch (100mm)', 'Wide Thermal Format'),
          ],
        ),
        const SizedBox(height: 16),
        _checkCard(
          title: 'Show Itemized Product GST Breakdown',
          subtitle: 'Print individual item GST rates (CGST/SGST) and tax slab summary on the bill',
          value: _draft.showItemizedGst,
          onChanged: (v) => setState(() => _draft = _draft.copyWith(showItemizedGst: v)),
        ),
        const SizedBox(height: 10),
        _checkCard(
          title: 'Show Customer Loyalty Points',
          subtitle: 'Print points earned, redeemed, and closing LTP balance on receipt',
          value: _draft.showLoyaltyPoints,
          onChanged: (v) => setState(() => _draft = _draft.copyWith(showLoyaltyPoints: v)),
        ),
        const SizedBox(height: 10),
        _checkCard(
          title: 'Show Customer Credit / Due Balance',
          subtitle: 'Print previous credit held, current due, and total outstanding balance',
          value: _draft.showCreditDueBalance,
          onChanged: (v) => setState(() => _draft = _draft.copyWith(showCreditDueBalance: v)),
        ),
      ],
    );
  }

  Widget _printerOption(String value, String title, String subtitle) {
    final active = _draft.printerWidth == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _draft = _draft.copyWith(printerWidth: value)),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 82,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFEFF6FF) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
              width: active ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  ),
                  Icon(
                    active ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 16,
                    color: active ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _checkCard({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                ],
              ),
            ),
            Checkbox(
              value: value,
              activeColor: const Color(0xFF2563EB),
              onChanged: (v) => onChanged(v ?? false),
            ),
          ],
        ),
      ),
    );
  }

  // ─── TAB 2: CREDIT & KHATA (Image 4) ───
  Widget _buildCreditKhataTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _draft = _draft.copyWith(allowCreditSales: !_draft.allowCreditSales)),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFED7AA)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Allow Credit Sales in POS Checkout', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF9A3412))),
                      SizedBox(height: 2),
                      Text('Permit cashiers to complete invoices on credit / khata with custom partial payments', style: TextStyle(fontSize: 11, color: Color(0xFFC2410C))),
                    ],
                  ),
                ),
                Checkbox(
                  value: _draft.allowCreditSales,
                  activeColor: const Color(0xFFEA580C),
                  onChanged: (v) => setState(() => _draft = _draft.copyWith(allowCreditSales: v ?? true)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.shieldCheck, size: 15, color: Color(0xFF0F172A)),
                  SizedBox(width: 6),
                  Text('Customer Credit Ledger Rules', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                ],
              ),
              SizedBox(height: 8),
              Text('When a customer is selected, their live outstanding credit held is automatically computed from unpaid invoices.', style: TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
              SizedBox(height: 4),
              Text('Credit limits defined in customer profiles prevent over-extending unauthorized credit during billing.', style: TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
              SizedBox(height: 4),
              Text('Every credit sale automatically updates the customer\'s balance and displays on their statement.', style: TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
            ],
          ),
        ),
      ],
    );
  }

  // ─── TAB 3: CUSTOMER VIEW (KIOSK) (Images 5 & 6) ───
  Widget _buildKioskTab() {
    final previewTitle = _storeNameCtrl.text.trim().isEmpty
        ? 'In-Store Self-Order Kiosk'
        : _storeNameCtrl.text.trim();
    final previewSubtitle = _subtitleCtrl.text.trim().isEmpty
        ? 'Browse our collection, add items to cart, and place your order directly'
        : _subtitleCtrl.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Master Kiosk Mode Toggle
        InkWell(
          onTap: () => setState(() => _draft = _draft.copyWith(kioskModeEnabled: !_draft.kioskModeEnabled)),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFC7D2FE)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Customer Self-Order Kiosk Mode', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF1E1B4B))),
                      SizedBox(height: 2),
                      Text('Enable this device to serve as a customer self-order kiosk with live cart & instant ordering', style: TextStyle(fontSize: 11, color: Color(0xFF4338CA))),
                    ],
                  ),
                ),
                Checkbox(
                  value: _draft.kioskModeEnabled,
                  activeColor: const Color(0xFF4F46E5),
                  onChanged: (v) => setState(() => _draft = _draft.copyWith(kioskModeEnabled: v ?? false)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Live Kiosk Header Preview
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text('LIVE KIOSK HEADER PREVIEW', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B))),
            Text('Updates in real-time', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _draft.kioskHeaderColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _draft.kioskAccentColor,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(child: Text(_draft.kioskEmoji, style: const TextStyle(fontSize: 18))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(previewTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text(previewSubtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: Color(0xFFCBD5E1))),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: const Text('Staff Exit', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Sub-tabs
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _subTabPill(0, 'Branding & Theme'),
              _subTabPill(1, 'Catalog & Layout'),
              _subTabPill(2, 'Special Offers'),
              _subTabPill(3, 'Order Flow'),
              _subTabPill(4, 'Payment & UPI'),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (_kioskSubTab == 0) ...[
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Store Display Name (Header Title)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _storeNameCtrl,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: 'My Store',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Welcome Subtitle / Tagline', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _subtitleCtrl,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: 'Browse our collection...',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Header Icon / Banner Emoji', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _emojis.map((em) {
              final active = _draft.kioskEmoji == em;
              return InkWell(
                onTap: () => setState(() => _draft = _draft.copyWith(kioskEmoji: em)),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: active ? const Color(0xFFEEF2FF) : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: active ? const Color(0xFF4F46E5) : const Color(0xFFE2E8F0),
                      width: active ? 1.5 : 1.0,
                    ),
                  ),
                  child: Center(child: Text(em, style: const TextStyle(fontSize: 16))),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          const Text('Header Background Color', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _headerColors.map((e) {
              final active = _draft.kioskHeaderColor.toARGB32() == e.value.toARGB32();
              return InkWell(
                onTap: () => setState(() => _draft = _draft.copyWith(kioskHeaderColor: e.value)),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: e.value,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: active ? Colors.white : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (active) ...[
                        const Icon(Icons.circle, size: 7, color: Colors.white),
                        const SizedBox(width: 5),
                      ],
                      Text(e.key, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          const Text('Brand Accent & Button Color', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _accentColors.map((e) {
              final active = _draft.kioskAccentColor.toARGB32() == e.value.toARGB32();
              return InkWell(
                onTap: () => setState(() => _draft = _draft.copyWith(kioskAccentColor: e.value)),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: e.value,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (active) ...[
                        const Icon(Icons.circle, size: 7, color: Colors.white),
                        const SizedBox(width: 5),
                      ],
                      Text(e.key, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ] else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              'Kiosk configuration uses your active catalog, offers, order flow, and UPI settings.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ),
      ],
    );
  }

  Widget _subTabPill(int idx, String label) {
    final active = _kioskSubTab == idx;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => setState(() => _kioskSubTab = idx),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFEEF2FF) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? const Color(0xFF4F46E5) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: active ? const Color(0xFF4338CA) : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
