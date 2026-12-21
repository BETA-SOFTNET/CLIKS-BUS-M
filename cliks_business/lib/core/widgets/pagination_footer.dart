import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Slices [items] to the given 0-indexed [page] with [pageSize] items per page.
List<T> paginateItems<T>(List<T> items, int page, {int pageSize = 10}) {
  if (items.isEmpty) return const [];
  final maxPage = (items.length - 1) ~/ pageSize;
  final safePage = page.clamp(0, maxPage);
  final start = safePage * pageSize;
  final end = math.min(start + pageSize, items.length);
  return items.sublist(start, end);
}

/// Reusable, overflow-safe pagination footer for tables and mobile card lists.
class PaginationFooter extends StatelessWidget {
  final int totalItems;
  final int currentPage;
  final int pageSize;
  final String itemLabel;
  final ValueChanged<int> onPageChanged;

  const PaginationFooter({
    super.key,
    required this.totalItems,
    required this.currentPage,
    this.pageSize = 10,
    required this.itemLabel,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (totalItems <= 0) return const SizedBox.shrink();
    final maxPage = (totalItems - 1) ~/ pageSize;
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
            width: 30,
            height: 30,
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

    return Padding(
      padding: const EdgeInsets.only(top: 14, left: 4, right: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              'Showing $start - $end of $totalItems $itemLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ),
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
                '${safePage + 1} / ${maxPage + 1}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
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
      ),
    );
  }
}
