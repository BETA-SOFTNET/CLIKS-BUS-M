
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/calculators.dart';
import '../viewmodels/falc_page.dart';
import 'calculator_dialog.dart';

class FalcPage extends ConsumerWidget {
  const FalcPage({super.key});

  static const Color primary = Color(0xFF166534);
  static const Color darkGreen = Color(0xFF064E3B);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGray = Color(0xFF64748B);
  static const Color borderColor = Color(0xFFE2E8F0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(falcViewModelProvider);
    final calculators = ref.watch(filteredCalculatorsProvider);
    final isMobile = MediaQuery.sizeOf(context).width < 768;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          isMobile ? 16 : 28,
          isMobile ? 16 : 30,
          isMobile ? 16 : 28,
          isMobile ? 116 : 30,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // PAGE HEADER
            _buildHeader(),

            const SizedBox(height: 30),

            // SEARCH BAR
            _buildSearchBar(ref),

            const SizedBox(height: 20),

            // CATEGORY TABS
            _buildCategoryTabs(ref, state),

            const SizedBox(height: 28),

            // CALCULATOR CARDS
            _buildCalculatorGrid(
              context,
              calculators,
            ),
          ],
        ),
      ),
    );
  }

  // ====================================
  // PAGE HEADER
  // ====================================

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            LucideIcons.calculator,
            color: Colors.white,
            size: 25,
          ),
        ),
        const SizedBox(width: 16),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Falc',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: darkGreen,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Calculate, compare and plan your personal finances.',
                style: TextStyle(
                  fontSize: 14,
                  color: textGray,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ====================================
  // SEARCH BAR
  // ====================================

  Widget _buildSearchBar(WidgetRef ref) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 525),
      child: TextField(
        onChanged: (value) {
          ref.read(falcViewModelProvider.notifier).search(value);
        },
        decoration: InputDecoration(
          hintText: 'Search calculators...',
          hintStyle: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 19,
            color: Color(0xFF94A3B8),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 17,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: borderColor,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: borderColor,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ====================================
  // CATEGORY TABS
  // ====================================

  Widget _buildCategoryTabs(
    WidgetRef ref,
    FalcState state,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _categoryButton(
              ref,
              'All Calculators',
              null,
              state.selectedCategory == null,
            ),

            ...CalculatorCategory.values.map((category) {
              return _categoryButton(
                ref,
                category.title,
                category,
                state.selectedCategory == category,
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _categoryButton(
    WidgetRef ref,
    String label,
    CalculatorCategory? category,
    bool selected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: 3),
      child: InkWell(
        onTap: () {
          ref
              .read(falcViewModelProvider.notifier)
              .selectCategory(category);
        },
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 17,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: selected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected
                  ? Colors.white
                  : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  // ====================================
  // RESPONSIVE CALCULATOR GRID
  // ====================================

  Widget _buildCalculatorGrid(
    BuildContext context,
    List<CalculatorTopic> calculators,
  ) {
    if (calculators.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 65),
        child: Center(
          child: Text(
            'No calculators found',
            style: TextStyle(
              fontSize: 15,
              color: textGray,
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final int columns = width >= 1050
            ? 3
            : width >= 650
                ? 2
                : 1;

        const double gap = 20;

        final double cardWidth =
            (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: calculators.map((calculator) {
            return SizedBox(
              width: cardWidth,
              child: _buildCalculatorCard(
                context,
                calculator,
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ====================================
  // CLICKABLE CALCULATOR CARD
  // ====================================

  Widget _buildCalculatorCard(
    BuildContext context,
    CalculatorTopic calculator,
  ) {
    return _ClickableCalculatorCard(
      key: ValueKey('falc-card-${calculator.id}'),
      calculator: calculator,
      onTap: () => showFalcCalculator(
        context,
        calculator.id,
      ),
    );
  }
}

// ========================================
// REUSABLE CLICKABLE CARD
// ALL 46 CALCULATORS
// ========================================

class _ClickableCalculatorCard extends StatefulWidget {
  const _ClickableCalculatorCard({
    super.key,
    required this.calculator,
    required this.onTap,
  });

  final CalculatorTopic calculator;
  final VoidCallback onTap;

  @override
  State<_ClickableCalculatorCard> createState() =>
      _ClickableCalculatorCardState();
}

class _ClickableCalculatorCardState
    extends State<_ClickableCalculatorCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(
      Radius.circular(18),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOut,
      constraints: const BoxConstraints(
        minHeight: 185,
      ),
      decoration: BoxDecoration(
        // Hover background
        color: _isHovered
            ? const Color(0xFFF4FCF7)
            : Colors.white,

        borderRadius: radius,

        // Hover border
        border: Border.all(
          color: _isHovered
              ? FalcPage.primary
              : FalcPage.borderColor,
          width: _isHovered ? 1.4 : 1,
        ),

        // Hover shadow
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: _isHovered ? 0.06 : 0.015,
            ),
            blurRadius: _isHovered ? 15 : 8,
            offset: Offset(
              0,
              _isHovered ? 6 : 3,
            ),
          ),
        ],
      ),

      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,

        // Entire card is clickable.
        child: InkWell(
          onTap: widget.onTap,

          // Detect mouse hover.
          onHover: (hovered) {
            if (_isHovered != hovered) {
              setState(() {
                _isHovered = hovered;
              });
            }
          },

          // Change mouse pointer into hand icon.
          mouseCursor: SystemMouseCursors.click,

          borderRadius: radius,
          hoverColor: Colors.transparent,

          // Click ripple effect.
          splashColor: FalcPage.primary.withValues(
            alpha: 0.10,
          ),

          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // =================================
                // CARD ICON AND TITLE
                // =================================

                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCF2E4),
                        borderRadius:
                            BorderRadius.circular(11),
                      ),
                      child: Icon(
                        widget.calculator.icon,
                        color: FalcPage.primary,
                        size: 21,
                      ),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Text(
                        widget.calculator.title,
                        style: const TextStyle(
                          color: FalcPage.darkGreen,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // =================================
                // CARD DESCRIPTION
                // =================================

                Text(
                  widget.calculator.description,
                  style: const TextStyle(
                    color: FalcPage.textGray,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 18),

                // =================================
                // CALCULATE TEXT AND ARROW
                // The whole card handles the tap.
                // =================================

                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Calculate',
                      style: TextStyle(
                        color: FalcPage.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),

                    SizedBox(width: 7),

                    Icon(
                      LucideIcons.arrowRight,
                      size: 16,
                      color: FalcPage.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
