import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum DashboardModuleId {
  financialKpiOverview,
  quickActionCenter,
  salesPerformanceAnalytics,
  topPerformingProducts,
  expenseDistributionBreakdown,
}

class DashboardModuleConfig {
  final DashboardModuleId id;
  final String title;
  final String description;
  final IconData icon;
  final Color iconColor;
  final Color iconBackgroundColor;
  final bool isVisible;

  const DashboardModuleConfig({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.iconColor,
    required this.iconBackgroundColor,
    this.isVisible = true,
  });

  DashboardModuleConfig copyWith({bool? isVisible}) {
    return DashboardModuleConfig(
      id: id,
      title: title,
      description: description,
      icon: icon,
      iconColor: iconColor,
      iconBackgroundColor: iconBackgroundColor,
      isVisible: isVisible ?? this.isVisible,
    );
  }
}

const List<DashboardModuleConfig> defaultDashboardModules = [
  DashboardModuleConfig(
    id: DashboardModuleId.financialKpiOverview,
    title: 'Financial KPI Overview',
    description: 'Total Invoices, Receivables, Payables, and Net Cash flow cards.',
    icon: LucideIcons.layoutGrid,
    iconColor: Color(0xFF166534),
    iconBackgroundColor: Color(0xFFDCF2E4),
  ),
  DashboardModuleConfig(
    id: DashboardModuleId.quickActionCenter,
    title: 'Quick Action Center',
    description: 'Instant shortcuts to invoices, products, expenses & tools.',
    icon: LucideIcons.zap,
    iconColor: Color(0xFF2563EB),
    iconBackgroundColor: Color(0xFFDBEAFE),
  ),
  DashboardModuleConfig(
    id: DashboardModuleId.salesPerformanceAnalytics,
    title: 'Sales Performance Analytics',
    description: 'Interactive monthly revenue graph with hover inspection & trends.',
    icon: LucideIcons.trendingUp,
    iconColor: Color(0xFF10B981),
    iconBackgroundColor: Color(0xFFD1FAE5),
  ),
  DashboardModuleConfig(
    id: DashboardModuleId.topPerformingProducts,
    title: 'Top Performing Products',
    description: 'Volume matrix and revenue drivers highlighting top selling items.',
    icon: LucideIcons.box,
    iconColor: Color(0xFF059669),
    iconBackgroundColor: Color(0xFFDCF2E4),
  ),
  DashboardModuleConfig(
    id: DashboardModuleId.expenseDistributionBreakdown,
    title: 'Expense Distribution Breakdown',
    description: 'Categorized expenditure donut breakdown with interactive legend.',
    icon: LucideIcons.receipt,
    iconColor: Color(0xFFEF4444),
    iconBackgroundColor: Color(0xFFFEE2E2),
  ),
];

class DashboardLayoutNotifier extends StateNotifier<List<DashboardModuleConfig>> {
  DashboardLayoutNotifier() : super(defaultDashboardModules);

  void saveLayout(List<DashboardModuleConfig> modules) {
    state = List<DashboardModuleConfig>.unmodifiable(modules);
  }

  void resetDefaults() {
    state = defaultDashboardModules;
  }
}

final dashboardLayoutProvider =
    StateNotifierProvider<DashboardLayoutNotifier, List<DashboardModuleConfig>>(
  (ref) => DashboardLayoutNotifier(),
);

class CustomizeDashboardLayoutDialog extends ConsumerStatefulWidget {
  const CustomizeDashboardLayoutDialog({super.key});

  @override
  ConsumerState<CustomizeDashboardLayoutDialog> createState() =>
      _CustomizeDashboardLayoutDialogState();
}

class _CustomizeDashboardLayoutDialogState
    extends ConsumerState<CustomizeDashboardLayoutDialog> {
  late List<DashboardModuleConfig> _draft;

  @override
  void initState() {
    super.initState();
    _draft = List<DashboardModuleConfig>.from(
      ref.read(dashboardLayoutProvider),
    );
  }

  void _moveUp(int index) {
    if (index <= 0) return;
    setState(() {
      final item = _draft.removeAt(index);
      _draft.insert(index - 1, item);
    });
  }

  void _moveDown(int index) {
    if (index >= _draft.length - 1) return;
    setState(() {
      final item = _draft.removeAt(index);
      _draft.insert(index + 1, item);
    });
  }

  void _toggleVisibility(int index) {
    setState(() {
      _draft[index] = _draft[index].copyWith(
        isVisible: !_draft[index].isVisible,
      );
    });
  }

  void _resetDefaults() {
    setState(() {
      _draft = List<DashboardModuleConfig>.from(defaultDashboardModules);
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final isMobile = media.width < 600;
    final isCompact = media.width < 380;
    final activeCount = _draft.where((m) => m.isVisible).length;

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : (isMobile ? 16 : 24),
        vertical: isMobile ? 20 : 28,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: media.height * (isMobile ? 0.88 : 0.84),
        ),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 14 : (isMobile ? 18 : 22)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: isCompact ? 32 : 36,
                    height: isCompact ? 32 : 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCF2E4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.slidersHorizontal,
                      size: isCompact ? 16 : 18,
                      color: const Color(0xFF166534),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Customize Dashboard Layout',
                          style: GoogleFonts.inter(
                            fontSize: isCompact ? 15 : (isMobile ? 16 : 17.5),
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Align priorities, reorder sections up/down, and toggle features visible on your dashboard.',
                          style: GoogleFonts.inter(
                            fontSize: isCompact ? 11.5 : 12.5,
                            color: const Color(0xFF64748B),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: Color(0xFF64748B),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Active count & Reset Defaults row
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$activeCount of ${_draft.length} modules active',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 11.5 : 12.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _resetDefaults,
                    icon: const Icon(
                      LucideIcons.rotateCcw,
                      size: 13,
                      color: Color(0xFF334155),
                    ),
                    label: Text(
                      'Reset Defaults',
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 11 : 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 8 : 12,
                        vertical: 7,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Reorderable module list
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _draft.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final module = _draft[index];
                    return _ModuleLayoutRow(
                      module: module,
                      index: index,
                      total: _draft.length,
                      isCompact: isCompact,
                      onMoveUp: () => _moveUp(index),
                      onMoveDown: () => _moveDown(index),
                      onToggleVisibility: () => _toggleVisibility(index),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Footer buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 12 : 18,
                          vertical: 11,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.inter(
                          fontSize: isCompact ? 12 : 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ref
                            .read(dashboardLayoutProvider.notifier)
                            .saveLayout(_draft);
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        LucideIcons.slidersHorizontal,
                        size: 14,
                        color: Colors.white,
                      ),
                      label: Text(
                        'Save Layout',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: isCompact ? 12 : 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F5B2E),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 12 : 18,
                          vertical: 11,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleLayoutRow extends StatelessWidget {
  final DashboardModuleConfig module;
  final int index;
  final int total;
  final bool isCompact;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onToggleVisibility;

  const _ModuleLayoutRow({
    required this.module,
    required this.index,
    required this.total,
    required this.isCompact,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onToggleVisibility,
  });

  @override
  Widget build(BuildContext context) {
    final canMoveUp = index > 0;
    final canMoveDown = index < total - 1;
    final isVisible = module.isVisible;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: isVisible ? Colors.white : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isVisible ? const Color(0xFFE2E8F0) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          // Up / Rank / Down column
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: canMoveUp ? onMoveUp : null,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    LucideIcons.arrowUp,
                    size: 13,
                    color: canMoveUp
                        ? const Color(0xFF475569)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
              Text(
                '#${index + 1}',
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF64748B),
                ),
              ),
              InkWell(
                onTap: canMoveDown ? onMoveDown : null,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    LucideIcons.arrowDown,
                    size: 13,
                    color: canMoveDown
                        ? const Color(0xFF475569)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(width: isCompact ? 8 : 12),

          // Module icon
          Container(
            width: isCompact ? 34 : 38,
            height: isCompact ? 34 : 38,
            decoration: BoxDecoration(
              color: module.iconBackgroundColor.withValues(
                alpha: isVisible ? 1.0 : 0.55,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              module.icon,
              size: isCompact ? 16 : 18,
              color: module.iconColor.withValues(alpha: isVisible ? 1.0 : 0.55),
            ),
          ),
          SizedBox(width: isCompact ? 8 : 12),

          // Title & description
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  module.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: isCompact ? 12.5 : 13.5,
                    fontWeight: FontWeight.w700,
                    color: isVisible
                        ? const Color(0xFF0F172A)
                        : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  module.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: isCompact ? 10.5 : 11.5,
                    color: const Color(0xFF64748B),
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: isCompact ? 6 : 10),

          // Visible / Hidden toggle pill
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggleVisibility,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? 8 : 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isVisible
                      ? const Color(0xFFDCF2E4)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isVisible
                        ? const Color(0xFFA7F3D0)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isVisible ? LucideIcons.eye : LucideIcons.eyeOff,
                      size: 13,
                      color: isVisible
                          ? const Color(0xFF166534)
                          : const Color(0xFF94A3B8),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isVisible ? 'Visible' : 'Hidden',
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 11 : 11.5,
                        fontWeight: FontWeight.w700,
                        color: isVisible
                            ? const Color(0xFF166534)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
