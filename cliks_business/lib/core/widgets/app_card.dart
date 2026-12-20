import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';

/// Reusable SaaS card replacing muddy Material [Card] elevation.
/// Features pure white background, 1px #E2E8F0 border, 12px radius, layered
/// Slate-900 shadows, and an optional clipped 3px top semantic accent bar.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? topAccentColor;
  final double borderRadius;
  final VoidCallback? onTap;
  final List<BoxShadow>? boxShadow;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.backgroundColor,
    this.borderColor,
    this.topAccentColor,
    this.borderRadius = 12,
    this.onTap,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final inner = padding != null ? Padding(padding: padding!, child: child) : child;

    final body = topAccentColor != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(
              (borderRadius - 1).clamp(0, double.infinity),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(height: 3, color: topAccentColor),
                inner,
              ],
            ),
          )
        : inner;

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.cardBackground,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? AppColors.border,
          width: 1,
        ),
        boxShadow: boxShadow ?? AppShadows.saasCard,
      ),
      child: onTap != null
          ? Material(
              color: Colors.transparent,
              borderRadius: radius,
              child: InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: body,
              ),
            )
          : body,
    );
  }
}
