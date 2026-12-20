import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';
import '../theme/text_styles.dart';
import 'app_card.dart';
import 'safe_currency_text.dart';

/// Unified modern SaaS KPI / summary card with:
/// - Clipped 3px top accent bar in semantic [accentColor]
/// - 16px internal padding & layered SaaS shadows via [AppCard]
/// - Top-right icon badge & uppercase Slate-500 label
/// - Bold tabular numeric value with -0.6 tracking and Tooltip safety
/// - Optional bottom status pill / sub-label (e.g. `• LIVE POSITION`)
class AppKpiCard extends StatelessWidget {
  final String label;
  final String? value;
  final double? numericAmount;
  final bool compactCurrency;
  final Color accentColor;
  final Color? iconBgColor;
  final Widget icon;
  final String? statusText;
  final Color? statusColor;
  final Widget? trailingBadge;
  final VoidCallback? onTap;

  const AppKpiCard({
    super.key,
    required this.label,
    this.value,
    this.numericAmount,
    this.compactCurrency = false,
    required this.accentColor,
    this.iconBgColor,
    required this.icon,
    this.statusText,
    this.statusColor,
    this.trailingBadge,
    this.onTap,
  }) : assert(value != null || numericAmount != null);

  @override
  Widget build(BuildContext context) {
    final badgeBg = iconBgColor ?? accentColor.withValues(alpha: 0.12);

    return AppCard(
      topAccentColor: accentColor,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.kpiLabel,
                ),
              ),
              const SizedBox(width: 8),
              trailingBadge ??
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(child: icon),
                  ),
            ],
          ),
          const SizedBox(height: 10),
          SafeCurrencyText(
            amount: numericAmount,
            formattedText: value,
            compact: compactCurrency,
            style: GoogleFonts.inter(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.6,
              fontFeatures: const [FontFeature.tabularFigures()],
              height: 1.15,
            ),
          ),
          if (statusText != null && statusText!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: statusColor ?? accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    statusText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
