import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle get display => GoogleFonts.inter(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        letterSpacing: -0.5,
        height: 1.25,
      );

  /// H1: 700 (Bold) with tight -0.5 tracking
  static TextStyle get h1 => GoogleFonts.inter(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        letterSpacing: -0.5,
        height: 1.3,
      );

  /// H2: 700 (Bold)
  static TextStyle get h2 => GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        letterSpacing: -0.5,
        height: 1.35,
      );

  /// H3: 700/600 Section title
  static TextStyle get h3 => GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        letterSpacing: -0.3,
        height: 1.4,
      );

  /// H4: 600 (Semi-bold)
  static TextStyle get h4 => GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
        letterSpacing: -0.2,
        height: 1.4,
      );

  static TextStyle get bodyLarge => GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.textPrimary,
        height: 1.5,
      );

  /// Base Font Size: 13px
  static TextStyle get bodyMedium => GoogleFonts.inter(
        fontSize: 13.0,
        fontWeight: FontWeight.w400,
        color: AppColors.textPrimary,
        height: 1.5,
      );

  static TextStyle get bodySmall => GoogleFonts.inter(
        fontSize: 12.0,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
        height: 1.45,
      );

  /// Table Header: Crisp uppercase/medium Slate 500
  static TextStyle get tableHeader => GoogleFonts.inter(
        fontSize: 12.0,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.3,
        height: 1.4,
      );

  /// Table Data: 13pt Inter with tabular figures
  static TextStyle get tableData => GoogleFonts.inter(
        fontSize: 13.0,
        fontWeight: FontWeight.w500,
        color: AppColors.textPrimary,
        fontFeatures: tabularFigures,
        height: 1.45,
      );

  /// Primary Green Text
  static TextStyle get primaryGreenText => GoogleFonts.inter(
        fontSize: 13.0,
        fontWeight: FontWeight.w600,
        color: AppColors.primaryGreen,
        height: 1.5,
      );

  static TextStyle get mono => const TextStyle(
        fontFamily: 'monospace',
        fontSize: 12,
        color: AppColors.textPrimary,
        fontFeatures: tabularFigures,
        height: 1.5,
      );

  static TextStyle get caption => GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
        letterSpacing: 0.2,
        height: 1.4,
      );

  static TextStyle get button => GoogleFonts.inter(
        fontSize: 13.0,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 1.4,
      );

  static TextStyle get overline => GoogleFonts.inter(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.6,
        height: 1.3,
      );

  /// KPI Label (uppercase medium #64748B)
  static TextStyle get kpiLabel => GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.6,
        height: 1.3,
      );

  /// KPI Financial Number (w800, -0.6 tracking, tabular figures)
  static TextStyle get kpiNumber => GoogleFonts.inter(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        letterSpacing: -0.6,
        fontFeatures: tabularFigures,
        height: 1.2,
      );

  static TextStyle get statLarge => GoogleFonts.inter(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        letterSpacing: -0.6,
        fontFeatures: tabularFigures,
        height: 1.2,
      );

  static TextStyle get statMedium => GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        letterSpacing: -0.5,
        fontFeatures: tabularFigures,
        height: 1.25,
      );
}

/// Alias for AppTextStyles conforming to design system naming convention
typedef AppTypography = AppTextStyles;
