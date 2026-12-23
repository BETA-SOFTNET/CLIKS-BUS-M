import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Shared POS product catalog pagination bar matching the desktop/mobile card style.
class PosProductPaginationBar extends StatelessWidget {
  static const int defaultPageSize = 12;

  final int totalItems;
  final int currentPage;
  final int pageSize;
  final String itemLabel;
  final ValueChanged<int> onPageChanged;
  final bool compact;

  const PosProductPaginationBar({
    super.key,
    required this.totalItems,
    required this.currentPage,
    required this.onPageChanged,
    this.pageSize = defaultPageSize,
    this.itemLabel = 'products',
    this.compact = false,
  });

  /// Returns the slice of [items] for 0-indexed [page].
  static List<T> paginate<T>(
    List<T> items,
    int page, {
    int pageSize = defaultPageSize,
  }) {
    if (items.isEmpty) return const [];
    final maxPage = (items.length - 1) ~/ pageSize;
    final safePage = page.clamp(0, maxPage);
    final start = safePage * pageSize;
    final end = math.min(start + pageSize, items.length);
    return items.sublist(start, end);
  }

  @override
  Widget build(BuildContext context) {
    if (totalItems <= 0) return const SizedBox.shrink();

    final totalPages = ((totalItems - 1) ~/ pageSize) + 1;
    final maxPage = totalPages - 1;
    final safePage = currentPage.clamp(0, maxPage);
    final start = (safePage * pageSize) + 1;
    final end = math.min((safePage + 1) * pageSize, totalItems);
    final canPrev = safePage > 0;
    final canNext = safePage < maxPage;

    Widget navBtn({
      required IconData icon,
      required bool enabled,
      required VoidCallback onTap,
      required String tooltip,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: compact ? 28 : 30,
            height: compact ? 28 : 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: enabled ? Colors.white : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: enabled
                    ? const Color(0xFFCBD5E1)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Icon(
              icon,
              size: 14,
              color: enabled
                  ? const Color(0xFF334155)
                  : const Color(0xFFCBD5E1),
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 16,
        vertical: compact ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text.rich(
              TextSpan(
                style: GoogleFonts.inter(
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF6B7280),
                ),
                children: [
                  const TextSpan(text: 'Showing '),
                  TextSpan(
                    text: '$start–$end',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const TextSpan(text: ' of '),
                  TextSpan(
                    text: '$totalItems',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                  TextSpan(text: ' $itemLabel'),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (totalPages > 1) ...[
            const SizedBox(width: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                navBtn(
                  icon: LucideIcons.chevronLeft,
                  enabled: canPrev,
                  tooltip: 'Previous page',
                  onTap: () => onPageChanged(safePage - 1),
                ),
                const SizedBox(width: 8),
                Text(
                  '${safePage + 1} / $totalPages',
                  style: GoogleFonts.inter(
                    fontSize: compact ? 11.5 : 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF334155),
                  ),
                ),
                const SizedBox(width: 8),
                navBtn(
                  icon: LucideIcons.chevronRight,
                  enabled: canNext,
                  tooltip: 'Next page',
                  onTap: () => onPageChanged(safePage + 1),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
