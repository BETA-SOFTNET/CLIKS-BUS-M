import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Centralized shadows design system for crisp SaaS cards, modals, and hover states.
class AppShadows {
  AppShadows._();

  /// Layered SaaS resting card shadow (#0F172A at 0.04 & 0.02)
  static const List<BoxShadow> saasCard = [
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x050F172A),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  /// Subtle shadow for light tiles and compact containers
  static const List<BoxShadow> subtle = [
    BoxShadow(
      color: Color(0x080F172A),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];

  /// Standard card resting shadow (aliased to layered SaaS card shadow)
  static const List<BoxShadow> card = saasCard;

  /// Elevated shadow for hover states and active interactive cards
  static List<BoxShadow> hover = [
    BoxShadow(
      color: const Color(0xFF0F172A).withValues(alpha: 0.07),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
    BoxShadow(
      color: AppColors.primaryGreen.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  /// High elevation for modals, popovers, and floating panels
  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x140F172A),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
    BoxShadow(
      color: Color(0x060F172A),
      blurRadius: 4,
      offset: Offset(0, 2),
    ),
  ];

  /// Brand tinted shadow for primary green CTA buttons and hero banners
  static List<BoxShadow> greenGlow = [
    BoxShadow(
      color: AppColors.primaryGreen.withValues(alpha: 0.22),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];
}
