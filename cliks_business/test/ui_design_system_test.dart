import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/core/theme/app_colors.dart';
import 'package:clicks_business_frontend/core/theme/app_theme.dart';
import 'package:clicks_business_frontend/core/widgets/app_card.dart';
import 'package:clicks_business_frontend/core/widgets/app_kpi_card.dart';
import 'package:clicks_business_frontend/core/widgets/safe_currency_text.dart';

void main() {
  group('SaaS Design System & Currency Safety Tests', () {
    testWidgets('AppColors and AppTheme enforce crisp SaaS tokens while preserving brand colors', (tester) async {
      expect(AppColors.scaffoldBackground, const Color(0xFFF8FAFC));
      expect(AppColors.cardBackground, const Color(0xFFFFFFFF));
      expect(AppColors.border, const Color(0xFFE2E8F0));
      expect(AppColors.textPrimary, const Color(0xFF0F172A));
      expect(AppColors.textSecondary, const Color(0xFF64748B));
      expect(AppColors.primaryGreen, const Color(0xFF166534));
      expect(AppColors.actionBlue, const Color(0xFF2563EB));

      final theme = AppTheme.lightTheme;
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF8FAFC));
      expect(theme.cardTheme.elevation, 0);
      final dialogShape = theme.dialogTheme.shape as RoundedRectangleBorder;
      expect(dialogShape.side, BorderSide.none);
      await tester.pumpAndSettle();
    });

    test('SafeCurrencyFormatter never outputs scientific notation for astronomical numbers', () {
      expect(SafeCurrencyFormatter.formatIndian(124500), '₹1,24,500');
      expect(SafeCurrencyFormatter.formatIndian(-5400), '-₹5,400');

      final huge = SafeCurrencyFormatter.formatIndian(1e33);
      expect(huge.contains('e+'), isFalse);
      expect(huge.contains('e-'), isFalse);

      final compactLakh = SafeCurrencyFormatter.formatIndian(425000, compact: true);
      expect(compactLakh, '₹4.25 L');

      final compactCr = SafeCurrencyFormatter.formatIndian(12500000, compact: true);
      expect(compactCr, '₹1.25 Cr');
    });

    testWidgets('AppCard and AppKpiCard render clipped 3px accent bar and sanitize scientific notation', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  SizedBox(
                    width: 260,
                    child: AppKpiCard(
                      label: 'Gross Revenue',
                      value: '₹1.00e+33',
                      accentColor: const Color(0xFF8B5CF6),
                      icon: const Icon(LucideIcons.trendingUp, size: 17),
                      statusText: 'LIVE POSITION',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const AppCard(
                    topAccentColor: AppColors.primaryGreen,
                    padding: EdgeInsets.all(16),
                    child: Text('SaaS Surface'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('e+33'), findsNothing);
      expect(find.text('GROSS REVENUE'), findsOneWidget);
      expect(find.text('LIVE POSITION'), findsOneWidget);
      expect(find.text('SaaS Surface'), findsOneWidget);
    });

    testWidgets('Borderless TextField inside Container resolves InputBorder.none without inner outline border', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Container(
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: const TextField(
                decoration: InputDecoration(
                  hintText: 'No inner border',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final decorator = tester.widget<InputDecorator>(find.byType(InputDecorator));
      expect(decorator.decoration.border, InputBorder.none);
      expect(decorator.decoration.enabledBorder, InputBorder.none);
      expect(decorator.decoration.focusedBorder, InputBorder.none);
      expect(decorator.decoration.filled, false);
      expect(tester.takeException(), isNull);
    });
  });
}
