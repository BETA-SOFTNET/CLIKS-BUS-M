import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_footer.dart';
import '../../../widgets/bento/bento.dart';
import '../sales_orders/models/sales_order_models.dart';
import '../sales_orders/providers/sales_orders_state_provider.dart';
import '../sales_orders/widgets/sales_order_form_dialog.dart';

class _TabItem {
  final String label;
  final IconData icon;
  _TabItem(this.label, this.icon);
}

class OrdersPage extends ConsumerStatefulWidget {
  const OrdersPage({super.key, this.embedded = false, this.onInvoiceConverted});

  final bool embedded;
  final VoidCallback? onInvoiceConverted;

  @override
  ConsumerState<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends ConsumerState<OrdersPage>
    with SingleTickerProviderStateMixin {
  int _activeTab = 0;
  int _ordersPage = 0;
  final TextEditingController _searchCtrl = TextEditingController();

  final List<_TabItem> _tabs = [
    _TabItem('Orders List', LucideIcons.package),
    _TabItem('Order Reports', LucideIcons.barChart3),
  ];

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(salesOrdersStateProvider).searchQuery;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : AppColors.primaryGreen,
      ),
    );
  }

  String _formatInr(double amount) {
    final negative = amount < 0;
    final absVal = amount.abs();
    final hasDecimals = (absVal - absVal.truncateToDouble()).abs() >= 0.005;
    final fixed = hasDecimals ? absVal.toStringAsFixed(2) : absVal.toStringAsFixed(0);
    final parts = fixed.split('.');
    final intPart = parts[0];
    String formattedInt;
    if (intPart.length <= 3) {
      formattedInt = intPart;
    } else {
      final last3 = intPart.substring(intPart.length - 3);
      var rest = intPart.substring(0, intPart.length - 3);
      final groups = <String>[];
      while (rest.length > 2) {
        groups.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) groups.insert(0, rest);
      formattedInt = '${groups.join(',')},$last3';
    }
    final decPart = parts.length > 1 ? '.${parts[1]}' : '';
    return '${negative ? '-' : ''}₹$formattedInt$decPart';
  }

  String _formatDate(DateTime? d, [String raw = '']) {
    if (d != null) {
      return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
    }
    if (raw.trim().isNotEmpty) return raw.trim();
    return '—';
  }

  Future<void> _openCreateOrder() async {
    await SalesOrderFormDialog.show(context);
  }

  Future<void> _openEditOrder(SalesOrderModel order) async {
    await SalesOrderFormDialog.show(context, existingOrder: order);
  }

  Future<void> _confirmAndDelete(SalesOrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${order.orderNumber}?'),
        content: Text(
          'Are you sure you want to delete sales order ${order.orderNumber} for ${order.customerName}? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(salesOrdersStateProvider.notifier).deleteOrder(order.id);
      _showSnack('Sales order ${order.orderNumber} deleted.');
    } catch (e) {
      _showSnack('Failed to delete order: $e', isError: true);
    }
  }

  Future<void> _confirmAndConvert(SalesOrderModel order) async {
    if (order.isConverted || order.isCancelled) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Convert to Sales Invoice'),
        content: Text(
          'Convert ${order.orderNumber} (${_formatInr(order.grandTotal)}) for ${order.customerName} into a live sales invoice?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Convert Now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final result = await ref
          .read(salesOrdersStateProvider.notifier)
          .convertToInvoice(order);
      final invLabel = result.invoiceNumber.isNotEmpty
          ? ' (${result.invoiceNumber})'
          : (result.invoiceId.isNotEmpty ? ' (Invoice #${result.invoiceId})' : '');
      _showSnack('Order ${order.orderNumber} converted to invoice$invLabel.');
      if (mounted) widget.onInvoiceConverted?.call();
    } catch (e) {
      _showSnack('Invoice conversion failed: $e', isError: true);
    }
  }

  Future<void> _pickDateRange(SalesOrdersState state) async {
    final now = DateTime.now();
    final initialRange = (state.dateFrom != null && state.dateTo != null)
        ? DateTimeRange(start: state.dateFrom!, end: state.dateTo!)
        : DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: initialRange,
    );
    if (picked != null && mounted) {
      ref
          .read(salesOrdersStateProvider.notifier)
          .setDateRange(picked.start, picked.end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersState = ref.watch(salesOrdersStateProvider);

    Widget content(bool isMobile) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(isMobile, ordersState),
        const SizedBox(height: 16),
        _buildTabSwitch(),
        const SizedBox(height: 16),
        if (ordersState.errorMessage != null && ordersState.orders.isNotEmpty)
          _buildErrorBanner(ordersState.errorMessage!),
        _activeTab == 0
            ? _buildOrdersListTab(isMobile, ordersState)
            : _buildReportsTab(isMobile, ordersState),
      ],
    );

    if (widget.embedded) {
      return LayoutBuilder(
        builder: (_, constraints) => content(constraints.maxWidth < 950),
      );
    }

    final isMobile = MediaQuery.sizeOf(context).width < 950;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: content(isMobile),
      ),
    );
  }

  Widget _buildHeader(bool isMobile, SalesOrdersState state) {
    if (!isMobile) {
      return MacOsSoftUiBentoHero(
        margin: EdgeInsets.zero,
        title: 'SALES ORDERS & COMMITMENTS',
        mainValue: _formatInr(state.pendingValue),
        subtitle:
            '${state.activeOrdersCount} active • ${state.confirmedCount} confirmed • ${state.completedCount} completed/invoiced',
        badgeText: state.isLoading ? 'SYNCING' : 'LIVE API',
        badgeIcon: LucideIcons.package,
        trailingAction: Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: state.isLoading
                  ? null
                  : () => ref
                      .read(salesOrdersStateProvider.notifier)
                      .loadAll(force: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textSlateDark,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: state.isLoading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.refreshCw, size: 14),
              label: Text(state.isLoading ? 'Syncing...' : 'Refresh'),
            ),
            ElevatedButton.icon(
              onPressed: _openCreateOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text(
                'New Sales Order',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        chips: [
          MacOsBentoHeroChip(
            label: 'PENDING VALUE',
            value: _formatInr(state.pendingValue),
            icon: LucideIcons.indianRupee,
            accentColor: const Color(0xFF0F766E),
          ),
          MacOsBentoHeroChip(
            label: 'ACTIVE ORDERS',
            value: '${state.activeOrdersCount}',
            icon: LucideIcons.clock,
            accentColor: const Color(0xFF0284C7),
          ),
          MacOsBentoHeroChip(
            label: 'CONFIRMED',
            value: '${state.confirmedCount}',
            icon: LucideIcons.circleCheck,
            accentColor: AppColors.primaryGreen,
          ),
          MacOsBentoHeroChip(
            label: 'COMPLETED',
            value: _formatInr(state.completedValue),
            icon: LucideIcons.checkCheck,
            accentColor: const Color(0xFF475569),
          ),
        ],
      ).animate().fadeIn(duration: 280.ms);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLightGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  LucideIcons.package,
                  size: 18,
                  color: AppColors.primaryGreen,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sales Orders',
                      style: GoogleFonts.inter(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSlateDark,
                      ),
                    ),
                    const Text(
                      'Manage orders, deliveries & invoice conversion',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh orders',
                onPressed: state.isLoading
                    ? null
                    : () => ref
                        .read(salesOrdersStateProvider.notifier)
                        .loadAll(force: true),
                icon: state.isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.refreshCw, size: 17),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openCreateOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text(
                'New Sales Order',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 2.1,
            children: [
              _mobileStatTile('PENDING VALUE', _formatInr(state.pendingValue)),
              _mobileStatTile('ACTIVE ORDERS', '${state.activeOrdersCount}'),
              _mobileStatTile('CONFIRMED', '${state.confirmedCount}'),
              _mobileStatTile('COMPLETED', _formatInr(state.completedValue)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mobileStatTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textSlateDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabSwitch() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: _tabs.asMap().entries.map((entry) {
          final idx = entry.key;
          final tab = entry.value;
          final isSelected = _activeTab == idx;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTab = idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primaryGreen : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tab.icon,
                      size: 14,
                      color: isSelected ? Colors.white : AppColors.secondaryText,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tab.label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : AppColors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.triangleAlert, size: 16, color: Color(0xFFDC2626)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
            ),
          ),
          TextButton(
            onPressed: () =>
                ref.read(salesOrdersStateProvider.notifier).loadAll(force: true),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersListTab(bool isMobile, SalesOrdersState state) {
    final orders = state.filteredOrders;

    return BentoCard(
      padding: EdgeInsets.all(isMobile ? 12 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFilterRow(isMobile, state),
          const SizedBox(height: 14),
          if (state.isLoading && state.orders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(color: AppColors.primaryGreen),
                    SizedBox(height: 12),
                    Text(
                      'Loading live sales orders...',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (state.errorMessage != null && state.orders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      LucideIcons.circleAlert,
                      size: 32,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      state.errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF991B1B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => ref
                          .read(salesOrdersStateProvider.notifier)
                          .loadAll(force: true),
                      icon: const Icon(LucideIcons.refreshCw, size: 14),
                      label: const Text('Retry Loading Orders'),
                    ),
                  ],
                ),
              ),
            )
          else if (orders.isEmpty)
            BentoEmptyState(
              icon: LucideIcons.package,
              title: state.orders.isEmpty
                  ? 'No Sales Orders Found'
                  : 'No Matching Sales Orders',
              subtitle: state.orders.isEmpty
                  ? 'Create a sales order to track customer commitments, delivery due dates, and one-click invoice conversion.'
                  : 'Adjust or clear your search, date range, or status filters to view recorded orders.',
              actionLabel:
                  state.orders.isEmpty ? 'Create Sales Order' : 'Clear Filters',
              onAction: state.orders.isEmpty
                  ? _openCreateOrder
                  : () {
                      _searchCtrl.clear();
                      ref.read(salesOrdersStateProvider.notifier).clearFilters();
                    },
            )
          else if (isMobile)
            Column(
              children: [
                ...paginateItems(orders, _ordersPage)
                    .map((order) => _buildMobileOrderCard(order, state)),
                PaginationFooter(
                  totalItems: orders.length,
                  currentPage: _ordersPage,
                  itemLabel: 'orders',
                  onPageChanged: (p) => setState(() => _ordersPage = p),
                ),
              ],
            )
          else
            Column(
              children: [
                _buildDesktopOrdersTable(
                  paginateItems(orders, _ordersPage),
                  state,
                ),
                PaginationFooter(
                  totalItems: orders.length,
                  currentPage: _ordersPage,
                  itemLabel: 'orders',
                  onPageChanged: (p) => setState(() => _ordersPage = p),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(bool isMobile, SalesOrdersState state) {
    final notifier = ref.read(salesOrdersStateProvider.notifier);
    const statusChoices = [
      'all',
      'pending',
      'confirmed',
      'processing',
      'shipped',
      'delivered',
      'converted',
      'cancelled',
    ];

    final searchField = Container(
      height: 38,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: notifier.setSearchQuery,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Search order #, customer, product...',
          hintStyle: const TextStyle(
            fontSize: 12,
            color: AppColors.secondaryText,
          ),
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 14,
            color: AppColors.secondaryText,
          ),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(LucideIcons.x, size: 14),
                  onPressed: () {
                    _searchCtrl.clear();
                    notifier.setSearchQuery('');
                  },
                )
              : null,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );

    final hasDates = state.dateFrom != null && state.dateTo != null;
    final dateButton = InkWell(
      onTap: () => _pickDateRange(state),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: hasDates ? AppColors.backgroundLightGreen : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasDates ? const Color(0xFF6EE7B7) : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.calendar,
              size: 13,
              color: AppColors.primaryGreen,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                hasDates
                    ? '${_formatDate(state.dateFrom)} → ${_formatDate(state.dateTo)}'
                    : 'Date Range',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSlateDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (hasDates) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () => notifier.setDateRange(null, null),
                child: const Icon(
                  LucideIcons.x,
                  size: 13,
                  color: AppColors.primaryGreen,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final statusDropdown = Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: statusChoices.contains(state.statusFilter.toLowerCase())
              ? state.statusFilter.toLowerCase()
              : 'all',
          isDense: true,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSlateDark,
            fontWeight: FontWeight.w600,
          ),
          items: statusChoices.map((s) {
            final label =
                s == 'all' ? 'All Status' : s[0].toUpperCase() + s.substring(1);
            return DropdownMenuItem<String>(value: s, child: Text(label));
          }).toList(),
          onChanged: (v) {
            if (v != null) notifier.setStatusFilter(v);
          },
        ),
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchField,
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              dateButton,
              statusDropdown,
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 10),
        dateButton,
        const SizedBox(width: 10),
        statusDropdown,
      ],
    );
  }

  Widget _statusPill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(SalesOrderModel order) {
    if (order.isConverted || order.isDelivered) {
      return _statusPill(
        order.displayStatus,
        const Color(0xFFDCFCE7),
        const Color(0xFF166534),
      );
    }
    if (order.isCancelled) {
      return _statusPill(
        order.displayStatus,
        const Color(0xFFFEE2E2),
        const Color(0xFF991B1B),
      );
    }
    if (order.isConfirmed) {
      return _statusPill(
        order.displayStatus,
        const Color(0xFFDBEAFE),
        const Color(0xFF1E40AF),
      );
    }
    return _statusPill(
      order.displayStatus,
      const Color(0xFFFEF3C7),
      const Color(0xFF92400E),
    );
  }

  Widget _buildDesktopOrdersTable(
    List<SalesOrderModel> orders,
    SalesOrdersState state,
  ) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.scaffoldBackground,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  'ORDER #',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  'CUSTOMER',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'DATES',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'TOTAL',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'STATUS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  'ACTIONS',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        ...orders.map((order) {
          final isConverting = state.convertingOrderIds.contains(order.id);
          final isDeleting = state.deletingOrderIds.contains(order.id);
          final delayed = order.isDelayed();

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.orderNumber,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSlateDark,
                        ),
                      ),
                      Text(
                        '${order.items.length} item${order.items.length == 1 ? '' : 's'}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.customerName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSlateDark,
                        ),
                      ),
                      if (order.items.isNotEmpty)
                        Text(
                          order.items.map((e) => e.name).join(', '),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ord: ${_formatDate(order.orderDate, order.rawOrderDate)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSlateDark,
                        ),
                      ),
                      Text(
                        'Due: ${_formatDate(order.deliveryDate, order.rawDeliveryDate)}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: delayed ? FontWeight.w700 : FontWeight.w400,
                          color: delayed
                              ? const Color(0xFFDC2626)
                              : AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatInr(order.grandTotal),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textSlateDark,
                        ),
                      ),
                      Text(
                        'Tax ${_formatInr(order.taxTotal)}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      _buildStatusBadge(order),
                      if (delayed)
                        _statusPill(
                          'Delayed',
                          const Color(0xFFFEE2E2),
                          const Color(0xFF991B1B),
                        ),
                      if (order.convertedInvoiceNumber != null &&
                          order.convertedInvoiceNumber!.isNotEmpty)
                        _statusPill(
                          order.convertedInvoiceNumber!,
                          const Color(0xFFE0F2FE),
                          const Color(0xFF075985),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (!order.isConverted && !order.isCancelled)
                        OutlinedButton.icon(
                          onPressed:
                              isConverting ? null : () => _confirmAndConvert(order),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryGreen,
                            side: const BorderSide(color: Color(0xFFA7F3D0)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                          ),
                          icon: isConverting
                              ? const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(LucideIcons.fileCheck2, size: 13),
                          label: Text(
                            isConverting ? 'Converting' : 'Convert',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      IconButton(
                        tooltip: 'Edit Order',
                        onPressed:
                            isDeleting ? null : () => _openEditOrder(order),
                        icon: const Icon(
                          LucideIcons.pencil,
                          size: 15,
                          color: AppColors.secondaryText,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete Order',
                        onPressed:
                            isDeleting ? null : () => _confirmAndDelete(order),
                        icon: isDeleting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(
                                LucideIcons.trash2,
                                size: 15,
                                color: Color(0xFFDC2626),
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
    );
  }

  Widget _buildMobileOrderCard(SalesOrderModel order, SalesOrdersState state) {
    final isConverting = state.convertingOrderIds.contains(order.id);
    final isDeleting = state.deletingOrderIds.contains(order.id);
    final delayed = order.isDelayed();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.orderNumber,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSlateDark,
                      ),
                    ),
                    Text(
                      order.customerName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(order),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Order: ${_formatDate(order.orderDate, order.rawOrderDate)}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText,
                ),
              ),
              Text(
                'Due: ${_formatDate(order.deliveryDate, order.rawDeliveryDate)}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: delayed ? FontWeight.w700 : FontWeight.w400,
                  color: delayed
                      ? const Color(0xFFDC2626)
                      : AppColors.secondaryText,
                ),
              ),
              Text(
                'Items: ${order.items.length}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatInr(order.grandTotal),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                    Text(
                      'Sub ${_formatInr(order.subtotal)} • GST ${_formatInr(order.taxTotal)}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 4,
                children: [
                  if (!order.isConverted && !order.isCancelled)
                    OutlinedButton(
                      onPressed:
                          isConverting ? null : () => _confirmAndConvert(order),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(
                        isConverting ? '...' : 'Convert',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(LucideIcons.pencil, size: 16),
                    onPressed: isDeleting ? null : () => _openEditOrder(order),
                  ),
                  IconButton(
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: Color(0xFFDC2626),
                    ),
                    onPressed:
                        isDeleting ? null : () => _confirmAndDelete(order),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReportsTab(bool isMobile, SalesOrdersState state) {
    final report = state.reportSummary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Pending Customer Orders
        BentoCard(
          padding: EdgeInsets.all(isMobile ? 14 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Pending Customer Orders',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSlateDark,
                      ),
                    ),
                  ),
                  _statusPill(
                    '${report.pendingOrdersCount} • ${_formatInr(report.pendingOrdersValue)}',
                    const Color(0xFFFEF3C7),
                    const Color(0xFF92400E),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (report.pendingOrders.isEmpty)
                const Text(
                  'No pending or active orders in this account/branch.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                )
              else
                ...report.pendingOrders.take(5).map(
                      (o) => _reportOrderTile(
                        o,
                        trailingText: _formatInr(o.grandTotal),
                      ),
                    ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Delayed Deliveries
        BentoCard(
          padding: EdgeInsets.all(isMobile ? 14 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Delayed Deliveries',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSlateDark,
                      ),
                    ),
                  ),
                  _statusPill(
                    '${report.delayedOrdersCount} overdue (${_formatInr(report.delayedOrdersValue)})',
                    report.delayedOrdersCount > 0
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFDCFCE7),
                    report.delayedOrdersCount > 0
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF166534),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (report.delayedOrders.isEmpty)
                Text(
                  'No delayed deliveries across ${report.totalOrdersCount} tracked orders.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                )
              else
                ...report.delayedOrders.map(
                  (o) => _reportOrderTile(
                    o,
                    trailingText: _formatInr(o.grandTotal),
                    highlightRed: true,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Fulfillment Efficiency Rate
        BentoCard(
          padding: EdgeInsets.all(isMobile ? 14 : 18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Fulfillment Efficiency Rate',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSlateDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${report.fulfilledOrConvertedCount} of ${report.totalOrdersCount - report.cancelledOrdersCount} active orders delivered or invoiced',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${report.fulfillmentEfficiencyPercent.toStringAsFixed(1)}%',
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryGreen,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Cancelled Orders Log
        BentoCard(
          padding: EdgeInsets.all(isMobile ? 14 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Cancelled Orders Log',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSlateDark,
                      ),
                    ),
                  ),
                  _statusPill(
                    '${report.cancelledOrdersCount} • ${_formatInr(report.cancelledOrdersValue)}',
                    const Color(0xFFF1F5F9),
                    const Color(0xFF475569),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (report.cancelledOrders.isEmpty)
                const Text(
                  'No cancelled orders recorded.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                )
              else
                ...report.cancelledOrders.take(5).map(
                      (o) => _reportOrderTile(
                        o,
                        trailingText: _formatInr(o.grandTotal),
                      ),
                    ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Top Customers Contribution
        BentoCard(
          padding: EdgeInsets.all(isMobile ? 14 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Top Customers Contribution',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textSlateDark,
                ),
              ),
              const SizedBox(height: 10),
              if (report.topCustomers.isEmpty)
                const Text(
                  'Customer contribution metrics will appear once orders are recorded.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                )
              else
                ...report.topCustomers.map(
                  (c) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.scaffoldBackground,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${c.customerName} (${c.ordersCount} orders)',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSlateDark,
                                ),
                              ),
                            ),
                            Text(
                              '${_formatInr(c.totalValue)} (${c.sharePercent.toStringAsFixed(1)}%)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: (c.sharePercent / 100.0).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE2E8F0),
                          color: AppColors.primaryGreen,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reportOrderTile(
    SalesOrderModel order, {
    required String trailingText,
    bool highlightRed = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlightRed
            ? const Color(0xFFFEF2F2)
            : AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlightRed ? const Color(0xFFFECACA) : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${order.orderNumber} • ${order.customerName}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSlateDark,
                  ),
                ),
                Text(
                  'Due: ${_formatDate(order.deliveryDate, order.rawDeliveryDate)} • Status: ${order.displayStatus}',
                  style: TextStyle(
                    fontSize: 11,
                    color: highlightRed
                        ? const Color(0xFF991B1B)
                        : AppColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            trailingText,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: highlightRed
                  ? const Color(0xFFDC2626)
                  : AppColors.textSlateDark,
            ),
          ),
        ],
      ),
    );
  }
}
