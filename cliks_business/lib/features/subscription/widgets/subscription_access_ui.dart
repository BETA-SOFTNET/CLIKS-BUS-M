import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/subscription_limits.dart';
import '../views/subscription_screen.dart';

Future<void> showSubscriptionLimit(
  BuildContext context,
  SubscriptionLimitException error,
) async {
  final upgrade = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: const Color(0xFF135029).withValues(alpha: 0.16),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Icon(
                      error.showUpgrade
                          ? LucideIcons.crown
                          : LucideIcons.alertCircle,
                      size: 24,
                      color: const Color(0xFF166534),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    error.showUpgrade ? 'Plan Limit Reached' : 'Access Check',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error.message,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: const Color(0xFF475569),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF334155),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Close',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      if (error.showUpgrade) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => Navigator.pop(context, true),
                            icon: const Icon(LucideIcons.sparkles, size: 15),
                            label: Text(
                              'View Plans',
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF135029),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (upgrade == true && context.mounted) await openSubscriptionPlans(context);
}

Future<void> openSubscriptionPlans(BuildContext context) => Navigator.of(
  context,
  rootNavigator: true,
).push<void>(MaterialPageRoute(builder: (_) => const SubscriptionScreen()));

class SubscriptionFeatureGate extends ConsumerWidget {
  const SubscriptionFeatureGate({
    super.key,
    required this.minimum,
    required this.builder,
    this.quota,
  });

  final BusinessTier minimum;
  final WidgetBuilder builder;
  final BusinessQuota? quota;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentSubscriptionLimitsProvider);
    return plan.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: Color(0xFF135029)),
      ),
      error: (_, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.wifiOff,
                  size: 28,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(height: 10),
                Text(
                  'Could not verify your subscription plan.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    final scope = ref.read(currentSubscriptionScopeProvider);
                    ref
                        .read(activeSubscriptionProvider(scope).notifier)
                        .reload();
                  },
                  icon: const Icon(LucideIcons.refreshCw, size: 14),
                  label: const Text('Retry'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF135029),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (limits) {
        final allowed = quota == null
            ? limits.tier.includes(minimum)
            : quota == BusinessQuota.warehouses
            ? limits.canRegisterWarehouse(0)
            : limits.limit(quota!) > 0;
        if (allowed) return builder(context);

        return LayoutBuilder(
          builder: (context, constraints) {
            final hasBoundedHeight = constraints.hasBoundedHeight;
            final lockCard = Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.86),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF135029)
                                  .withValues(alpha: 0.12),
                              blurRadius: 32,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF166534),
                                    Color(0xFF0E4D34),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF166534)
                                        .withValues(alpha: 0.28),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                LucideIcons.lock,
                                size: 28,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFBBF7D0),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.sparkles,
                                    size: 13,
                                    color: Color(0xFF15803D),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Requires ${minimum.label}',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF15803D),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Unlock This Feature',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              quota == null
                                  ? 'Your current plan (${limits.tier.label}) does not include this module. Upgrade to ${minimum.label} or higher to unlock full access.'
                                  : 'Your current plan (${limits.tier.label}) does not include ${quota!.label}. Upgrade to ${minimum.label} or higher to continue.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                color: const Color(0xFF475569),
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => openSubscriptionPlans(context),
                                icon: const Icon(
                                  LucideIcons.arrowUpRight,
                                  size: 17,
                                ),
                                label: Text(
                                  'Upgrade Plan',
                                  style: GoogleFonts.inter(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF135029),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );

            return Stack(
              fit: hasBoundedHeight ? StackFit.expand : StackFit.loose,
              children: [
                // Semi-transparent blurred preview of the gated page behind
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.42,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                        child: builder(context),
                      ),
                    ),
                  ),
                ),
                // Soft frosted tint overlay
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFFF6FAF7).withValues(alpha: 0.58),
                          const Color(0xFFEBF5EE).withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                  ),
                ),
                // Stylish glassmorphic lock card
                if (hasBoundedHeight)
                  Center(child: SingleChildScrollView(child: lockCard))
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 380),
                    child: lockCard,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

Future<bool> confirmSubscriptionQuota(
  BuildContext context,
  WidgetRef ref,
  BusinessQuota quota, {
  Future<int> Function(SubscriptionLimits)? count,
}) async {
  try {
    await ref.read(subscriptionAccessProvider).checkQuota(quota, count: count);
    return context.mounted;
  } on SubscriptionLimitException catch (error) {
    if (context.mounted) await showSubscriptionLimit(context, error);
    return false;
  } catch (_) {
    if (context.mounted) {
      await showSubscriptionLimit(
        context,
        const SubscriptionLimitException(
          'Could not check current usage. Try again.',
          showUpgrade: false,
        ),
      );
    }
    return false;
  }
}
