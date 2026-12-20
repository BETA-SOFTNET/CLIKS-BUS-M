import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/warehouse_models.dart';
import '../providers/warehouses_state_provider.dart';

class WarehouseProductsListDialog extends ConsumerStatefulWidget {
  final WarehouseFacilityModel warehouse;

  const WarehouseProductsListDialog({super.key, required this.warehouse});

  @override
  ConsumerState<WarehouseProductsListDialog> createState() =>
      _WarehouseProductsListDialogState();
}

class _WarehouseProductsListDialogState
    extends ConsumerState<WarehouseProductsListDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<WarehouseStockRowModel> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(warehousesStateProvider.notifier)
          .fetchProductsForWarehouse(widget.warehouse);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(warehousesStateProvider);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _items.where((it) {
      if (q.isEmpty) return true;
      final meta = state.productsById[it.productId];
      final cat = it.categoryName.isNotEmpty
          ? it.categoryName
          : (meta?.categoryName ?? '');
      return it.productName.toLowerCase().contains(q) ||
          it.sku.toLowerCase().contains(q) ||
          cat.toLowerCase().contains(q);
    }).toList();

    final totalValue = _items.fold<double>(0.0, (sum, it) {
      final meta = state.productsById[it.productId];
      return sum + (it.effectiveValuation(meta?.purchasePrice) ?? 0.0);
    });

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 680;
    final codeLabel = widget.warehouse.code.isNotEmpty
        ? widget.warehouse.code
        : 'WH-${widget.warehouse.id}';

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 780,
          constraints: const BoxConstraints(maxWidth: 820, maxHeight: 680),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Blue Banner Header matching screenshot
              Container(
                width: double.infinity,
                color: const Color(0xFF2563EB),
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Icon(
                        LucideIcons.warehouse,
                        size: 17,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.warehouse.name} — Products List',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Facility Code: $codeLabel | Total Items: ${_items.length}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          LucideIcons.x,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Search & Total Inventory Value bar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: isMobile ? double.infinity : 260,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search product, SKU...',
                          hintStyle: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF94A3B8),
                          ),
                          prefixIcon: const Icon(
                            LucideIcons.search,
                            size: 15,
                            color: Color(0xFF94A3B8),
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Total Inventory Value: ',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          formatWarehouseInr(totalValue),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Body
              Flexible(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : (_error != null
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _error!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFFDC2626),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                  onPressed: _load,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        : (filtered.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 48),
                                child: Center(
                                  child: Text(
                                    'No products found in this warehouse.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                              )
                            : SingleChildScrollView(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 0, 20, 20),
                                child: isMobile
                                    ? _buildMobileCards(filtered, state)
                                    : _buildDesktopTable(filtered, state),
                              ))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopTable(
    List<WarehouseStockRowModel> items,
    WarehousesState state,
  ) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = math.max(680.0, c.maxWidth);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: w,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    color: const Color(0xFFF8FAFC),
                    child: const Row(
                      children: [
                        Expanded(flex: 20, child: _ModalTh('Product Name')),
                        Expanded(flex: 15, child: _ModalTh('SKU Code')),
                        Expanded(flex: 14, child: _ModalTh('Category')),
                        Expanded(flex: 12, child: _ModalTh('Stock / Qty')),
                        Expanded(flex: 10, child: _ModalTh('Unit')),
                        Expanded(flex: 12, child: _ModalTh('Unit Cost')),
                        Expanded(flex: 15, child: _ModalTh('Status')),
                      ],
                    ),
                  ),
                  ...items.map((it) {
                    final meta = state.productsById[it.productId];
                    final unit = it.unit.isNotEmpty
                        ? it.unit
                        : (meta?.unit ?? 'PCS');
                    final cat = it.categoryName.isNotEmpty
                        ? it.categoryName
                        : (meta?.categoryName.isNotEmpty == true
                            ? meta!.categoryName
                            : '—');
                    final unitCost = it.avgCost ??
                        (meta != null && meta.purchasePrice > 0
                            ? meta.purchasePrice
                            : null);
                    final status = it.stockStatusLabel(meta?.minStockLevel);
                    final isOut = status == 'Out of Stock';
                    final isLow = status == 'Low Stock';

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Color(0xFFF1F5F9)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 20,
                            child: Text(
                              it.productName,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 15,
                            child: Text(
                              it.sku.isNotEmpty ? it.sku : '—',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 14,
                            child: Text(
                              cat,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              '${it.quantity}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: isOut
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF059669),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 10,
                            child: Text(
                              unit,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              unitCost != null
                                  ? formatWarehouseInr(unitCost)
                                  : '—',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 15,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _statusBadge(status, isOut, isLow),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileCards(
    List<WarehouseStockRowModel> items,
    WarehousesState state,
  ) {
    return Column(
      children: items.map((it) {
        final meta = state.productsById[it.productId];
        final unit = it.unit.isNotEmpty ? it.unit : (meta?.unit ?? 'PCS');
        final cat = it.categoryName.isNotEmpty
            ? it.categoryName
            : (meta?.categoryName ?? '—');
        final unitCost = it.avgCost ??
            (meta != null && meta.purchasePrice > 0 ? meta.purchasePrice : null);
        final status = it.stockStatusLabel(meta?.minStockLevel);
        final isOut = status == 'Out of Stock';
        final isLow = status == 'Low Stock';

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      it.productName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _statusBadge(status, isOut, isLow),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${it.sku.isNotEmpty ? 'SKU: ${it.sku} • ' : ''}$cat',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Qty: ${it.quantity} $unit',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: isOut
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF059669),
                    ),
                  ),
                  Text(
                    'Cost: ${unitCost != null ? formatWarehouseInr(unitCost) : '—'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _statusBadge(String status, bool isOut, bool isLow) {
    final bg = isOut
        ? const Color(0xFFFEF2F2)
        : (isLow ? const Color(0xFFFFFBEB) : const Color(0xFFECFDF5));
    final fg = isOut
        ? const Color(0xFFDC2626)
        : (isLow ? const Color(0xFFD97706) : const Color(0xFF059669));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _ModalTh extends StatelessWidget {
  final String text;
  const _ModalTh(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFF475569),
        ),
      );
}
