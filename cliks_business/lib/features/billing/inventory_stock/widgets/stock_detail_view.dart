import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/stock_models.dart';
import '../providers/stocks_state_provider.dart';
import 'record_stock_inward_dialog.dart';
import 'stock_count_adjustment_dialog.dart';

class StockDetailView extends ConsumerStatefulWidget {
  final StockRecordModel initialStock;
  final VoidCallback onBack;

  const StockDetailView({
    super.key,
    required this.initialStock,
    required this.onBack,
  });

  @override
  ConsumerState<StockDetailView> createState() => _StockDetailViewState();
}

class _StockDetailViewState extends ConsumerState<StockDetailView> {
  StockRecordModel? _detailStock;
  List<StockMovementModel> _ledger = const [];
  bool _loading = true;
  String _activeLogFilter = 'all'; // all, inward, outward, adjustments
  String _intervalFilter = 'all'; // all, today, 7d, 30d
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadDetailAndLedger();
  }

  @override
  void didUpdateWidget(covariant StockDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialStock.id != widget.initialStock.id ||
        oldWidget.initialStock.productId != widget.initialStock.productId) {
      _detailStock = null;
      _ledger = const [];
      _loadDetailAndLedger();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetailAndLedger() async {
    if (!mounted) return;
    setState(() => _loading = true);

    final notifier = ref.read(stocksStateProvider.notifier);
    final results = await Future.wait([
      notifier.fetchStockDetail(
        stockId: widget.initialStock.id,
        productId: widget.initialStock.productId,
      ),
      notifier.fetchStockItemHistory(
        stockId: widget.initialStock.id,
        productId: widget.initialStock.productId,
        warehouseId: widget.initialStock.warehouseId,
      ),
    ]);

    if (!mounted) return;
    final fetchedDetail = results[0] as StockRecordModel?;
    final fetchedHistory = results[1] as List<StockMovementModel>;
    setState(() {
      _detailStock = fetchedDetail;
      _ledger = fetchedHistory;
      _loading = false;
    });
  }

  StockRecordModel _effectiveStock(StocksState state) {
    final fromState = state.stocks.where((s) => s.id == widget.initialStock.id);
    return _detailStock ??
        (fromState.isNotEmpty ? fromState.first : widget.initialStock);
  }

  List<StockMovementModel> _filteredMovements(List<StockMovementModel> source) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final q = _searchCtrl.text.trim().toLowerCase();

    return source.where((m) {
      if (_activeLogFilter == 'inward' && !m.isInward) return false;
      if (_activeLogFilter == 'outward' && !m.isOutward) return false;
      if (_activeLogFilter == 'adjustments' && !m.isAdjustment) return false;

      if (_intervalFilter != 'all' && m.createdAt != null) {
        final dt = m.createdAt!;
        if (_intervalFilter == 'today' && dt.isBefore(todayStart)) {
          return false;
        }
        if (_intervalFilter == '7d' &&
            dt.isBefore(todayStart.subtract(const Duration(days: 6)))) {
          return false;
        }
        if (_intervalFilter == '30d' &&
            dt.isBefore(todayStart.subtract(const Duration(days: 29)))) {
          return false;
        }
      }

      if (q.isNotEmpty) {
        final hay = [
          m.referenceNumber,
          m.handledBy,
          m.counterparty,
          m.reason,
          m.warehouseName,
          m.type,
        ].join(' ').toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _openInwardDialog(
    StockRecordModel stock,
    double? avgCost,
  ) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => RecordStockInwardDialog(
        stock: stock,
        defaultUnitRate: avgCost,
        onSuccess: _loadDetailAndLedger,
      ),
    );
    if (changed == true) {
      await _loadDetailAndLedger();
    }
  }

  Future<void> _openAuditAdjustmentDialog(StockRecordModel stock) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => StockCountAdjustmentDialog(
        stock: stock,
        onSuccess: _loadDetailAndLedger,
      ),
    );
    if (changed == true) {
      await _loadDetailAndLedger();
    }
  }

  void _copyExportSummary(
    StockRecordModel stock,
    List<StockMovementModel> logs,
    String unit,
  ) {
    final buf = StringBuffer()
      ..writeln('Date,Type,Reference,HandledBy,Counterparty,QtyIn,QtyOut,Balance,Notes');
    for (final m in logs) {
      buf.writeln(
        '${formatDisplayDate(m.createdAt)},${m.type},${m.referenceNumber},${m.handledBy},${m.counterparty},${m.qtyIn},${m.qtyOut},${m.balanceAfter ?? ''},${m.reason}',
      );
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied ${stock.productName} ($unit) ledger CSV (${logs.length} rows) to clipboard.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(stocksStateProvider);
    final stock = _effectiveStock(state);
    final prodMeta = state.productsById[stock.productId];
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;
    final isNarrowDesktop = width < 1060;

    final unit = (stock.unit.isNotEmpty ? stock.unit : prodMeta?.unit ?? 'PCS')
        .toUpperCase();
    final sku = stock.sku.isNotEmpty ? stock.sku : (prodMeta?.sku ?? '');
    final hsn = stock.hsnCode.isNotEmpty
        ? stock.hsnCode
        : (prodMeta?.hsnCode ?? '');
    final barcode = stock.barcode.isNotEmpty
        ? stock.barcode
        : (prodMeta?.barcode.isNotEmpty == true ? prodMeta!.barcode : sku);
    final category = stock.categoryName.isNotEmpty
        ? stock.categoryName
        : (prodMeta?.categoryName ?? '');
    final avgCost = stock.effectiveUnitCost(prodMeta?.purchasePrice);
    final sellingPrice = stock.sellingPrice ?? prodMeta?.sellingPrice;
    final valuation = stock.effectiveValuation(prodMeta?.purchasePrice);
    final rackParts = [
      if (stock.rackLocation.isNotEmpty)
        stock.rackLocation
      else if (prodMeta?.rackLocation.isNotEmpty == true)
        prodMeta!.rackLocation,
      if (stock.shelfLocation.isNotEmpty)
        stock.shelfLocation
      else if (prodMeta?.shelfLocation.isNotEmpty == true)
        prodMeta!.shelfLocation,
      if (stock.binLocation.isNotEmpty)
        stock.binLocation
      else if (prodMeta?.binLocation.isNotEmpty == true)
        prodMeta!.binLocation,
    ];
    final rackText = rackParts.isNotEmpty ? rackParts.join(' • ') : '—';
    final primaryVendor = stock.primaryVendor.isNotEmpty
        ? stock.primaryVendor
        : (prodMeta?.primaryVendor.isNotEmpty == true
            ? prodMeta!.primaryVendor
            : '—');

    final sourceLogs = _ledger.isNotEmpty
        ? _ledger
        : state.movements
            .where((m) => m.productId == stock.productId)
            .toList();
    final filteredLogs = _filteredMovements(sourceLogs);

    final totalInwardQty = sourceLogs.isNotEmpty
        ? sourceLogs.fold<int>(0, (sum, m) => sum + m.qtyIn)
        : stock.quantity;
    final totalOutwardQty = sourceLogs.fold<int>(0, (sum, m) => sum + m.qtyOut);
    final outwardSalesValue = sourceLogs
        .where((m) => m.isOutward)
        .fold<double>(
          0.0,
          (sum, m) =>
              sum + (m.qtyOut * (m.unitRate ?? sellingPrice ?? 0.0)),
        );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          isMobile ? 14 : 24,
          isMobile ? 14 : 20,
          isMobile ? 14 : 24,
          isMobile ? 96 : 40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopHeader(
              stock: stock,
              sku: sku,
              avgCost: avgCost,
              sourceLogs: sourceLogs,
              unit: unit,
              isMobile: isMobile,
            ),
            const SizedBox(height: 16),
            _buildThreeSummaryCards(
              stock: stock,
              sku: sku,
              hsn: hsn,
              barcode: barcode,
              category: category,
              unit: unit,
              avgCost: avgCost,
              sellingPrice: sellingPrice,
              valuation: valuation,
              rackText: rackText,
              primaryVendor: primaryVendor,
              isStacked: isNarrowDesktop,
            ),
            const SizedBox(height: 14),
            _buildKpiRow(
              unit: unit,
              totalInwardQty: totalInwardQty,
              inwardValuation: valuation ??
                  (avgCost != null ? totalInwardQty * avgCost : 0.0),
              totalOutwardQty: totalOutwardQty,
              outwardSalesValue: outwardSalesValue,
              liveBalance: stock.quantity,
              movementsCount: sourceLogs.length,
              isMobile: isMobile,
            ),
            const SizedBox(height: 16),
            _buildTransactionLogSection(
              stock: stock,
              unit: unit,
              sourceLogs: sourceLogs,
              filteredLogs: filteredLogs,
              isMobile: isMobile,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader({
    required StockRecordModel stock,
    required String sku,
    required double? avgCost,
    required List<StockMovementModel> sourceLogs,
    required String unit,
    required bool isMobile,
  }) {
    final statusLabel = stock.quantity <= 0
        ? 'OUT OF STOCK'
        : (stock.isLowStock ? 'LOW STOCK' : 'IN STOCK');
    final statusColor = stock.quantity <= 0
        ? const Color(0xFFDC2626)
        : (stock.isLowStock
            ? const Color(0xFFD97706)
            : const Color(0xFF15803D));
    final statusBg = stock.quantity <= 0
        ? const Color(0xFFFEF2F2)
        : (stock.isLowStock
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFECFDF5));

    final leftSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: widget.onBack,
          icon: const Icon(LucideIcons.arrowLeft, size: 14),
          label: const Text(
            'Back to Stock Registry',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF334155),
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Inventory  /  Stock Register  /  ${stock.productName}',
          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              stock.productName,
              style: TextStyle(
                fontSize: isMobile ? 20 : 24,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF0F172A),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '● $statusLabel',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: statusColor,
                ),
              ),
            ),
            if (sku.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'SKU: $sku',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
          ],
        ),
      ],
    );

    final rightActions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ElevatedButton.icon(
          onPressed: () => _openInwardDialog(stock, avgCost),
          icon: const Icon(LucideIcons.plus, size: 15),
          label: const Text(
            'Log Purchase / Inward',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF065F46),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _openAuditAdjustmentDialog(stock),
          icon: const Icon(LucideIcons.slidersHorizontal, size: 14),
          label: const Text(
            'Audit Adjustment',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF0F172A),
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Export Ledger CSV',
          onPressed: () => _copyExportSummary(stock, sourceLogs, unit),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(LucideIcons.download, size: 16),
        ),
        IconButton(
          tooltip: 'Refresh Stock Detail',
          onPressed: _loadDetailAndLedger,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(LucideIcons.refreshCw, size: 16),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leftSection,
          const SizedBox(height: 12),
          rightActions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: leftSection),
        const SizedBox(width: 16),
        rightActions,
      ],
    );
  }

  Widget _buildThreeSummaryCards({
    required StockRecordModel stock,
    required String sku,
    required String hsn,
    required String barcode,
    required String category,
    required String unit,
    required double? avgCost,
    required double? sellingPrice,
    required double? valuation,
    required String rackText,
    required String primaryVendor,
    required bool isStacked,
  }) {
    final card1 = _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'PRODUCT IDENTITY & BARCODE',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              if (category.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    category,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                CustomPaint(
                  size: const Size(170, 36),
                  painter: _BarcodePainter(barcode.isEmpty ? 'STOCK' : barcode),
                ),
                const SizedBox(height: 4),
                Text(
                  barcode.isNotEmpty ? barcode : '—',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              'Standard Code-128 / GS1 Scannable Barcode',
              style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _miniFieldBox(
                  'SKU CODE',
                  sku.isNotEmpty ? sku : '—',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _miniFieldBox(
                  'HSN / SAC',
                  hsn.isNotEmpty ? hsn : '—',
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final card2 = _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'CURRENT STOCK & VALUATION',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Unit: $unit',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Column(
              children: [
                Text(
                  '${stock.quantity} $unit',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF065F46),
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'PHYSICAL STOCK ON HAND',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF047857),
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _miniMetricBox(
                  'AVAILABLE',
                  '${stock.effectiveAvailableStock}',
                  const Color(0xFF059669),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniMetricBox(
                  'DAMAGED',
                  '${stock.damagedQty ?? 0}',
                  const Color(0xFFDC2626),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniMetricBox(
                  'EXPIRED',
                  '${stock.expiredQty ?? 0}',
                  const Color(0xFFD97706),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Valuation:',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  valuation != null ? formatInr(valuation) : '—',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF065F46),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final card3 = _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'GODOWN STORAGE & SOURCING',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.mapPin,
                      size: 12,
                      color: Color(0xFF059669),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        stock.warehouseName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _kvRow('Rack / Shelf / Bin:', rackText),
          const Divider(height: 16, color: Color(0xFFF1F5F9)),
          _kvRow(
            'Avg Purchase Cost:',
            avgCost != null ? formatInr(avgCost) : '—',
          ),
          const Divider(height: 16, color: Color(0xFFF1F5F9)),
          _kvRow(
            'Selling Retail Rate:',
            sellingPrice != null && sellingPrice > 0
                ? formatInr(sellingPrice)
                : '—',
            valueColor: const Color(0xFF059669),
          ),
          const Divider(height: 16, color: Color(0xFFF1F5F9)),
          _kvRow('Primary Vendor:', primaryVendor),
        ],
      ),
    );

    if (isStacked) {
      return Column(
        children: [
          card1,
          const SizedBox(height: 12),
          card2,
          const SizedBox(height: 12),
          card3,
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: card1),
          const SizedBox(width: 14),
          Expanded(child: card2),
          const SizedBox(width: 14),
          Expanded(child: card3),
        ],
      ),
    );
  }

  Widget _buildKpiRow({
    required String unit,
    required int totalInwardQty,
    required double inwardValuation,
    required int totalOutwardQty,
    required double outwardSalesValue,
    required int liveBalance,
    required int movementsCount,
    required bool isMobile,
  }) {
    final cards = [
      _kpiCard(
        title: 'TOTAL INWARD PROCURED',
        value: '+$totalInwardQty $unit',
        subtitle: 'Valuation: ${formatInr(inwardValuation)}',
        valueColor: const Color(0xFF0F172A),
        icon: LucideIcons.trendingUp,
        iconColor: const Color(0xFF059669),
      ),
      _kpiCard(
        title: 'TOTAL OUTWARD DISPATCHED',
        value: '-$totalOutwardQty $unit',
        subtitle: 'Total Sales: ${formatInr(outwardSalesValue)}',
        valueColor: const Color(0xFF0F172A),
        icon: LucideIcons.trendingDown,
        iconColor: const Color(0xFFDC2626),
      ),
      _kpiCard(
        title: 'CURRENT LIVE BALANCE',
        value: '$liveBalance $unit',
        subtitle: 'Verified In Godown',
        valueColor: const Color(0xFF0F172A),
        subtitleColor: const Color(0xFF059669),
        icon: LucideIcons.boxes,
        iconColor: const Color(0xFF2563EB),
      ),
      _kpiCard(
        title: 'AUDIT TRAIL EVENTS',
        value: '$movementsCount Movements',
        subtitle: 'Chronological Log History',
        valueColor: const Color(0xFF0F172A),
        icon: LucideIcons.clock,
        iconColor: const Color(0xFF7C3AED),
      ),
    ];

    if (isMobile) {
      return Column(
        children: cards
            .map((c) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: c,
                ))
            .toList(),
      );
    }

    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildTransactionLogSection({
    required StockRecordModel stock,
    required String unit,
    required List<StockMovementModel> sourceLogs,
    required List<StockMovementModel> filteredLogs,
    required bool isMobile,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(LucideIcons.package, size: 18, color: Color(0xFF92400E)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Stock Transaction Log & Procurement History',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Full audit ledger recording when stock was purchased, who received it, customer dispatches, and resulting balances.',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _logFilterTab('all', 'All Logs (${sourceLogs.length})'),
                  _logFilterTab('inward', 'Purchases & Inward (PO)'),
                  _logFilterTab('outward', 'Sales & Outward'),
                  _logFilterTab('adjustments', 'Adjustments'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              SizedBox(
                width: isMobile ? double.infinity : 300,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by PO #, who received, vendor, notes...',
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
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text(
                      'INTERVAL:',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _intervalChip('all', 'All Time'),
                    const SizedBox(width: 6),
                    _intervalChip('today', 'Today'),
                    const SizedBox(width: 6),
                    _intervalChip('7d', 'Last 7 Days'),
                    const SizedBox(width: 6),
                    _intervalChip('30d', 'Last 30 Days'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (filteredLogs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 32),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Center(
                child: Text(
                  'No transaction logs found for this filter.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                ),
              ),
            )
          else if (isMobile)
            Column(
              children: filteredLogs
                  .map((m) => _buildMobileLogCard(m, stock, unit))
                  .toList(),
            )
          else
            _buildDesktopLogTable(filteredLogs, stock, unit),
        ],
      ),
    );
  }

  Widget _buildDesktopLogTable(
    List<StockMovementModel> logs,
    StockRecordModel stock,
    String unit,
  ) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = math.max(1120.0, c.maxWidth);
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
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Expanded(flex: 11, child: _Th('DATE & TIME')),
                      Expanded(flex: 13, child: _Th('TYPE')),
                      Expanded(flex: 12, child: _Th('REFERENCE / BILL #')),
                      Expanded(flex: 12, child: _Th('WHEN PURCHASED')),
                      Expanded(flex: 14, child: _Th('WHO RECEIVED / HANDLED')),
                      Expanded(flex: 14, child: _Th('VENDOR / COUNTERPARTY')),
                      Expanded(flex: 10, child: _Th('QTY IN (+)')),
                      Expanded(flex: 9, child: _Th('QTY OUT (-)')),
                      Expanded(flex: 10, child: _Th('BALANCE')),
                      Expanded(flex: 15, child: _Th('GODOWN & NOTES')),
                    ],
                  ),
                ),
                ...logs.map((m) {
                  final dateText = formatDisplayDate(m.createdAt);
                  final timeText = m.createdAt != null
                      ? '${m.createdAt!.hour.toString().padLeft(2, '0')}:${m.createdAt!.minute.toString().padLeft(2, '0')}'
                      : '';
                  final isIn = m.isInward;
                  final isOut = m.isOutward;
                  final typeBg = isIn
                      ? const Color(0xFFECFDF5)
                      : (isOut
                          ? const Color(0xFFFEF2F2)
                          : const Color(0xFFF5F3FF));
                  final typeColor = isIn
                      ? const Color(0xFF059669)
                      : (isOut
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF7C3AED));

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
                          flex: 11,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dateText,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (timeText.isNotEmpty)
                                Text(
                                  timeText,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 13,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: typeBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                m.type,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: typeColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: Text(
                            m.referenceNumber.isNotEmpty
                                ? m.referenceNumber
                                : '—',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: Text(
                            m.whenPurchasedLabel.isNotEmpty
                                ? m.whenPurchasedLabel
                                : formatDisplayDate(m.createdAt),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(
                            m.handledBy.isNotEmpty ? m.handledBy : '—',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(
                            m.counterparty.isNotEmpty ? m.counterparty : '—',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Expanded(
                          flex: 10,
                          child: Text(
                            m.qtyIn > 0 ? '+${m.qtyIn} $unit' : '—',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: m.qtyIn > 0
                                  ? const Color(0xFF059669)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 9,
                          child: Text(
                            m.qtyOut > 0 ? '-${m.qtyOut} $unit' : '—',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: m.qtyOut > 0
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 10,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${m.balanceAfter ?? stock.quantity} $unit',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF065F46),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 15,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.warehouseName.isNotEmpty
                                    ? m.warehouseName
                                    : stock.warehouseName,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (m.reason.isNotEmpty)
                                Text(
                                  m.reason,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                            ],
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
    );
  }

  Widget _buildMobileLogCard(
    StockMovementModel m,
    StockRecordModel stock,
    String unit,
  ) {
    final isIn = m.isInward;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                m.type,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isIn
                      ? const Color(0xFF059669)
                      : const Color(0xFFDC2626),
                ),
              ),
              Text(
                formatDisplayDate(m.createdAt),
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              if (m.referenceNumber.isNotEmpty)
                Text(
                  'Ref: ${m.referenceNumber}',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              if (m.handledBy.isNotEmpty)
                Text(
                  'By: ${m.handledBy}',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                ),
              if (m.counterparty.isNotEmpty)
                Text(
                  m.counterparty,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                m.qtyIn > 0
                    ? '+${m.qtyIn} $unit'
                    : (m.qtyOut > 0 ? '-${m.qtyOut} $unit' : '${m.quantity} $unit'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: m.qtyIn > 0
                      ? const Color(0xFF059669)
                      : const Color(0xFFDC2626),
                ),
              ),
              Text(
                'Bal: ${m.balanceAfter ?? stock.quantity} $unit',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF065F46),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _logFilterTab(String key, String label) {
    final active = _activeLogFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _activeLogFilter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0F172A) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _intervalChip(String key, String label) {
    final active = _intervalFilter == key;
    return InkWell(
      onTap: () => setState(() => _intervalFilter = key),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF065F46) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _cardShell({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: child,
      );

  Widget _miniFieldBox(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      );

  Widget _miniMetricBox(String label, String value, Color valueColor) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
          ],
        ),
      );

  Widget _kvRow(String label, String value, {Color? valueColor}) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: valueColor ?? const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      );

  Widget _kpiCard({
    required String title,
    required String value,
    required String subtitle,
    required Color valueColor,
    Color? subtitleColor,
    required IconData icon,
    required Color iconColor,
  }) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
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
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
                Icon(icon, size: 14, color: iconColor),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: valueColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: subtitleColor ?? const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      );
}

class _Th extends StatelessWidget {
  final String text;
  const _Th(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: Color(0xFF64748B),
        ),
      );
}

class _BarcodePainter extends CustomPainter {
  final String code;
  const _BarcodePainter(this.code);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF0F172A);
    var x = 4.0;
    final units = code.codeUnits;
    var i = 0;
    while (x < size.width - 4) {
      final seed = units[i % units.length] + i * 7;
      final barW = (seed % 3) + 1.2;
      final gap = ((seed ~/ 3) % 2) + 1.5;
      if (x + barW <= size.width - 4) {
        canvas.drawRect(Rect.fromLTWH(x, 0, barW, size.height), paint);
      }
      x += barW + gap;
      i++;
    }
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter oldDelegate) =>
      oldDelegate.code != code;
}
