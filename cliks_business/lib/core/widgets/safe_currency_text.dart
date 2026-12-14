import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/text_styles.dart';

/// UI-only currency formatter & text widget that prevents raw scientific
/// notation (e.g. ₹1.00e+33) or clipped KPI values while displaying compact
/// Indian units when values exceed readable bounds, with full hover tooltips.
class SafeCurrencyFormatter {
  SafeCurrencyFormatter._();

  /// Formats [amount] using Indian comma grouping (e.g. `₹1,24,500`).
  /// For astronomical floats (`>= 1e12`), falls back to compact Indian suffix
  /// formatting so Dart never emits `1.00e+33` scientific notation.
  static String formatIndian(
    double amount, {
    bool withSymbol = true,
    bool compact = false,
  }) {
    if (amount.isNaN || amount.isInfinite) {
      return withSymbol ? '₹0' : '0';
    }
    final isNeg = amount < 0;
    final abs = amount.abs();
    final sym = withSymbol ? '₹' : '';

    if (abs >= 1e12 || (compact && abs >= 1e5)) {
      return formatIndianCompact(amount, withSymbol: withSymbol);
    }

    if (abs == 0) return '${sym}0';

    String fixedStr;
    if (abs == abs.roundToDouble()) {
      fixedStr = abs.toStringAsFixed(0);
    } else {
      fixedStr = abs.toStringAsFixed(2);
      if (fixedStr.endsWith('.00')) {
        fixedStr = fixedStr.substring(0, fixedStr.length - 3);
      } else if (fixedStr.endsWith('0')) {
        fixedStr = fixedStr.substring(0, fixedStr.length - 1);
      }
    }

    final parts = fixedStr.split('.');
    var intPart = parts[0];
    final decPart = parts.length > 1 ? '.${parts[1]}' : '';

    if (intPart.length > 3) {
      final last3 = intPart.substring(intPart.length - 3);
      final rest = intPart.substring(0, intPart.length - 3);
      final grouped = rest.replaceAllMapped(
        RegExp(r'(\d+?)(?=(\d{2})+$)'),
        (m) => '${m[1]},',
      );
      intPart = '$grouped,$last3';
    }
    return '${isNeg ? '-' : ''}$sym$intPart$decPart';
  }

  /// Compact Indian currency format (`K`, `L`, `Cr`, and large `T Cr+` tiers)
  /// guaranteed never to output exponential `e+` notation.
  static String formatIndianCompact(
    double amount, {
    bool withSymbol = true,
  }) {
    if (amount.isNaN || amount.isInfinite) {
      return withSymbol ? '₹0' : '0';
    }
    final isNeg = amount < 0;
    final abs = amount.abs();
    final sym = withSymbol ? '₹' : '';
    final prefix = isNeg ? '-$sym' : sym;

    if (abs < 1000) {
      return '$prefix${abs.round()}';
    }
    if (abs < 1e5) {
      return '$prefix${_trimDec(abs / 1e3)} K';
    }
    if (abs < 1e7) {
      return '$prefix${_trimDec(abs / 1e5)} L';
    }
    if (abs < 1e12) {
      return '$prefix${_trimDec(abs / 1e7)} Cr';
    }
    if (abs < 1e19) {
      return '$prefix${_trimDec(abs / 1e12)} L Cr';
    }
    // Astronomical float (>= 1e19): never emit raw `1.00e+33`
    return '$prefix${formatIndian(999999999999, withSymbol: false).replaceAll('9,99,99,99,99,999', '999+')} Cr+';
  }

  static String _trimDec(double v) {
    final s = v.toStringAsFixed(2);
    if (s.endsWith('.00')) return s.substring(0, s.length - 3);
    if (s.endsWith('0')) return s.substring(0, s.length - 1);
    return s;
  }
}

class SafeCurrencyText extends StatelessWidget {
  final double? amount;
  final String? formattedText;
  final bool compact;
  final TextStyle? style;
  final int maxLines;
  final Alignment alignment;

  const SafeCurrencyText({
    super.key,
    this.amount,
    this.formattedText,
    this.compact = false,
    this.style,
    this.maxLines = 1,
    this.alignment = Alignment.centerLeft,
  }) : assert(amount != null || formattedText != null);

  @override
  Widget build(BuildContext context) {
    final displayText = formattedText != null
        ? _sanitizeRawDisplay(formattedText!)
        : SafeCurrencyFormatter.formatIndian(amount!, compact: compact);

    final tooltipText = amount != null
        ? SafeCurrencyFormatter.formatIndian(amount!, compact: false)
        : displayText;

    final effectiveStyle = (style ?? AppTextStyles.kpiNumber).copyWith(
      fontFamily: GoogleFonts.inter().fontFamily,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final textWidget = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        displayText,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: effectiveStyle,
      ),
    );

    if (tooltipText == displayText && !compact) {
      return textWidget;
    }

    return Tooltip(
      message: tooltipText,
      child: textWidget,
    );
  }

  /// Guards any legacy string-formatted values containing scientific notation.
  static String _sanitizeRawDisplay(String raw) {
    final expMatch = RegExp(r'(-?₹?)\s*([0-9]+(?:\.[0-9]+)?)[eE]\+?([0-9]+)')
        .firstMatch(raw);
    if (expMatch == null) return raw;
    final parsed = double.tryParse(
      '${expMatch.group(2)}e${expMatch.group(3)}',
    );
    final isNeg = (expMatch.group(1) ?? '').contains('-');
    if (parsed == null || parsed.isInfinite) {
      return '${isNeg ? '-' : ''}₹999+ Cr+';
    }
    return SafeCurrencyFormatter.formatIndianCompact(
      isNeg ? -parsed : parsed,
      withSymbol: raw.contains('₹'),
    );
  }
}
