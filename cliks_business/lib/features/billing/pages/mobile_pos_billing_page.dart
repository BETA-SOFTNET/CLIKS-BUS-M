import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/mobile_pos_models.dart';
import '../pos/models/pos_models.dart';
import '../pos/providers/pos_state_provider.dart';
import '../widgets/mobile_pos/mobile_pos_utils.dart';
import '../providers/mobile_pos_header_provider.dart';
import '../widgets/mobile_pos/mobile_customer_bar.dart';
import '../widgets/mobile_pos/mobile_product_card.dart';
import '../widgets/mobile_pos/mobile_cart_sheet.dart';
import '../widgets/mobile_pos/mobile_payment_sheet.dart';
import '../widgets/mobile_pos/mobile_history_sheet.dart';
import '../widgets/mobile_pos/mobile_held_carts_sheet.dart';
import '../widgets/mobile_pos/mobile_stock_adjustment_sheet.dart';
import '../widgets/mobile_pos/mobile_edit_product_sheet.dart';
import '../widgets/pos_product_pagination_bar.dart';
import '../widgets/pos_settings_dialog.dart';
import '../widgets/quick_register_item_dialog.dart';

class MobilePosBillingPage extends ConsumerStatefulWidget {
  const MobilePosBillingPage({super.key});

  @override
  ConsumerState<MobilePosBillingPage> createState() =>
      _MobilePosBillingPageState();
}

class _MobilePosBillingPageState extends ConsumerState<MobilePosBillingPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _selectedWarehouse = 'All Warehouses';
  int _productPage = 0;

  final List<String> _warehouses = ['All Warehouses'];

  final List<String> _categories = ['All'];

  // Customers
  late List<MobileCustomer> _customers;
  late MobileCustomer _selectedCustomer;

  // Products Catalogue
  late List<MobilePosProduct> _products;

  // Active Cart Items
  late List<MobileCartItem> _cart;

  // Financial Modifiers
  double _discountPercent = 0.0;
  double _discountFlat = 0.0;
  DiscountMode _discountMode = DiscountMode.percentage;
  double _gstRate = 0.18; // 18% default
  double _ptsRedeemed = 0.0;
  double _pointValue = 1.0;

  // Hold Carts
  final List<MobileHeldCart> _heldCarts = [];

  // Sales History Register
  late List<MobilePosSale> _salesHistory;

  @override
  void initState() {
    super.initState();

    _customers = [MobileCustomer.walkIn];
    _selectedCustomer = MobileCustomer.walkIn;
    _products = [];
    _cart = [];
    _salesHistory = [];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(posStateProvider.notifier).initializeIfNeeded();
        _syncHeaderProvider();
      }
    });
  }

  MobilePosProduct _toMobileProduct(PosProductModel p, PosState state) {
    return MobilePosProduct(
      id: p.id,
      name: p.name,
      sku: p.sku.isNotEmpty ? 'SKU: ${p.sku}' : 'SKU: -',
      category: p.category.isNotEmpty ? p.category : 'General',
      price: p.sellingPrice,
      stock: state.effectiveStock(p),
      unit: p.unit.isNotEmpty ? p.unit : 'PCS',
      gstRate: p.gstRate > 0 ? p.gstRate / 100.0 : 0.0,
      barcode: p.barcode.isNotEmpty ? p.barcode : null,
    );
  }

  MobileCustomer _toMobileCustomer(PosCustomerModel c) {
    return MobileCustomer(
      id: c.id,
      name: c.name,
      phone: c.phone,
      email: c.email,
      gstin: c.gstin.isNotEmpty ? c.gstin : 'Unregistered',
      businessName: c.custCode,
      loyaltyPoints: c.pointsBalance,
    );
  }

  void _syncFromPosState(PosState posState) {
    // Warehouses
    final whNames = <String>['All Warehouses'];
    for (final w in posState.warehouses) {
      if (w.name.isNotEmpty && !whNames.contains(w.name)) {
        whNames.add(w.name);
      }
    }
    _warehouses
      ..clear()
      ..addAll(whNames);
    if (posState.selectedWarehouseId.isEmpty) {
      _selectedWarehouse = 'All Warehouses';
    } else {
      final matched = posState.warehouses.where(
        (w) => w.id == posState.selectedWarehouseId,
      );
      if (matched.isNotEmpty) {
        _selectedWarehouse = matched.first.name;
      }
    }

    // Categories
    final cats = <String>['All'];
    for (final c in posState.categories) {
      if (c.name.isNotEmpty && !cats.contains(c.name)) {
        cats.add(c.name);
      }
    }
    _categories
      ..clear()
      ..addAll(cats);
    if (!_categories.contains(_selectedCategory)) {
      _selectedCategory = 'All';
    }

    // Products
    _products = posState.products
        .map((p) => _toMobileProduct(p, posState))
        .toList();

    // Customers
    _customers = [
      MobileCustomer.walkIn,
      ...posState.customers.map(_toMobileCustomer),
    ];
    if (posState.selectedCustomer != null) {
      _selectedCustomer = _toMobileCustomer(posState.selectedCustomer!);
    } else {
      _selectedCustomer = MobileCustomer.walkIn;
    }

    // Held carts
    _heldCarts
      ..clear()
      ..addAll(
        posState.heldCarts.map((h) {
          final items = h.rawItems.map((raw) {
            final pid = (raw['product_id'] ?? raw['id'] ?? '').toString();
            final qty =
                int.tryParse((raw['qty'] ?? raw['quantity'] ?? 1).toString()) ??
                1;
            final matchedProd = _products.where((p) => p.id == pid);
            final prod = matchedProd.isNotEmpty
                ? matchedProd.first
                : MobilePosProduct(
                    id: pid,
                    name: (raw['name'] ?? 'Item').toString(),
                    sku: '',
                    category: 'General',
                    price:
                        double.tryParse(
                          (raw['price'] ?? raw['rate'] ?? 0).toString(),
                        ) ??
                        0,
                    stock: 99,
                  );
            return MobileCartItem(product: prod, quantity: qty);
          }).toList();
          final total = items.fold<double>(0.0, (s, e) => s + e.total);
          final cust = _customers.firstWhere(
            (c) => c.id == h.customerId,
            orElse: () => MobileCustomer(
              id: h.customerId ?? 'walk-in',
              name: h.customerName?.isNotEmpty == true
                  ? h.customerName!
                  : 'Walk-in Client',
              isWalkIn: h.customerId == null,
            ),
          );
          return MobileHeldCart(
            id: h.id,
            customer: cust,
            items: items,
            heldAt: h.createdAt,
            totalAmount: total,
          );
        }),
      );

    // Sales History
    _salesHistory = posState.orders.map((o) {
      final dt = o.createdAt;
      final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      final timeStr =
          '${hour12.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
      return MobilePosSale(
        billNo: o.orderNumber.isNotEmpty ? o.orderNumber : o.id,
        customer: o.customerName.isNotEmpty ? o.customerName : 'Walk-in Client',
        itemCount: o.items.fold<int>(0, (s, i) => s + i.qty),
        totalAmount: o.grandTotal,
        paymentMode: o.paymentMode.isNotEmpty ? o.paymentMode : 'Cash',
        time: timeStr,
      );
    }).toList();

    // Sync active cart from PosState if local cart is empty and provider has items
    if (_cart.isEmpty && posState.cart.isNotEmpty) {
      _cart = posState.cart
          .map(
            (line) => MobileCartItem(
              product: _toMobileProduct(line.product, posState),
              quantity: line.quantity,
            ),
          )
          .toList();
    }
    _ptsRedeemed = posState.loyaltyPointsRedeemed.toDouble();
    _pointValue = posState.loyaltySettings.pointValue;
  }

  void _syncCartToProvider() {
    final notifier = ref.read(posStateProvider.notifier);
    final posState = ref.read(posStateProvider);
    notifier.clearCart();
    for (final line in _cart) {
      final match = posState.products.where((p) => p.id == line.product.id);
      if (match.isNotEmpty) {
        for (int i = 0; i < line.quantity; i++) {
          notifier.addToCart(match.first);
        }
      }
    }
  }

  void _syncHeaderProvider() {
    ref.read(mobilePosHeaderProvider.notifier).registerCallbacks(
          onOpenWarehousePicker: _showWarehousePicker,
          onOpenHeldCarts: _openHeldCarts,
          onOpenHistory: _openSalesHistory,
          onQuickAddProduct: _openQuickAddProduct,
          onOpenSettings: _openPosSettings,
          selectedWarehouse: _selectedWarehouse,
          warehouses: _warehouses,
          heldCartsCount: _heldCarts.length,
        );
  }

  void _showWarehousePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.of(ctx).padding.bottom,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                const Icon(
                  LucideIcons.warehouse,
                  size: 18,
                  color: MobilePosColors.primaryGreen,
                ),
                const SizedBox(width: 8),
                Text(
                  'Select POS Warehouse',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: MobilePosColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: MobilePosColors.border),
            const SizedBox(height: 8),
            ..._warehouses.map((wh) {
              final isSelected = wh == _selectedWarehouse;
              return InkWell(
                onTap: () {
                  Navigator.pop(ctx);
                  final posState = ref.read(posStateProvider);
                  final match = posState.warehouses.where((w) => w.name == wh);
                  final whId = match.isNotEmpty ? match.first.id : '';
                  ref.read(posStateProvider.notifier).selectWarehouse(whId);
                  setState(() {
                    _selectedWarehouse = wh;
                  });
                  _syncHeaderProvider();
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? MobilePosColors.lightGreen
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? MobilePosColors.accentGreen.withValues(alpha: 0.3)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.store,
                            size: 16,
                            color: isSelected
                                ? MobilePosColors.primaryGreen
                                : MobilePosColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            wh,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? MobilePosColors.primaryGreen
                                  : MobilePosColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      if (isSelected)
                        const Icon(
                          LucideIcons.check,
                          size: 18,
                          color: MobilePosColors.accentGreen,
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════════
  // CART & FINANCIAL CALCULATIONS
  // ═════════════════════════════════════════════════════════════════
  int _getCartQuantity(String productId) {
    for (final item in _cart) {
      if (item.product.id == productId) return item.quantity;
    }
    return 0;
  }

  int _getAvailableStock(MobilePosProduct product) {
    final inCart = _getCartQuantity(product.id);
    final available = product.stock - inCart;
    return available < 0 ? 0 : available;
  }

  void _addToCart(MobilePosProduct product) {
    final available = _getAvailableStock(product);
    if (available <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${product.name} is out of available stock!',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: MobilePosColors.danger,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      final index = _cart.indexWhere((line) => line.product.id == product.id);
      if (index >= 0) {
        _cart[index].quantity++;
      } else {
        _cart.add(MobileCartItem(product: product, quantity: 1));
      }
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added ${product.name} to cart',
          style: GoogleFonts.inter(),
        ),
        backgroundColor: MobilePosColors.darkGreen,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 900),
      ),
    );
  }

  void _incrementCartItem(int index) {
    final line = _cart[index];
    if (line.quantity >= line.product.stock) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cannot add more. Only ${line.product.stock} ${line.product.unit} available in stock!',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: MobilePosColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      line.quantity++;
    });
  }

  void _decrementCartItem(int index) {
    setState(() {
      if (_cart[index].quantity > 1) {
        _cart[index].quantity--;
      } else {
        _cart.removeAt(index);
      }
    });
  }

  void _removeCartItem(int index) {
    setState(() {
      _cart.removeAt(index);
    });
  }

  void _clearCart() {
    setState(() {
      _cart.clear();
      _discountPercent = 0.0;
      _discountFlat = 0.0;
    });
  }

  Future<void> _holdCart() async {
    if (_cart.isEmpty) return;

    _syncCartToProvider();
    final label = _selectedCustomer.isWalkIn
        ? 'Counter Hold'
        : _selectedCustomer.name;
    try {
      await ref.read(posStateProvider.notifier).holdCurrentCart(label: label);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to hold cart: $e', style: GoogleFonts.inter()),
          behavior: SnackBarBehavior.floating,
          backgroundColor: MobilePosColors.danger,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _cart.clear();
      _discountPercent = 0.0;
      _discountFlat = 0.0;
      _selectedCustomer = MobileCustomer.walkIn;
      _syncFromPosState(ref.read(posStateProvider));
    });
    _syncHeaderProvider();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Order marked as ON HOLD (${_heldCarts.length} hold orders)',
          style: GoogleFonts.inter(),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: MobilePosColors.warning,
      ),
    );
  }

  Future<void> _restoreHeldCart(MobileHeldCart held) async {
    final posState = ref.read(posStateProvider);
    final match = posState.heldCarts.where((h) => h.id == held.id);
    if (match.isNotEmpty) {
      await ref.read(posStateProvider.notifier).restoreHeldCart(match.first);
    }
    if (!mounted) return;
    setState(() {
      _selectedCustomer = held.customer;
      _cart = List.from(held.items);
    });
    _syncHeaderProvider();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Hold cart restored to active checkout.',
          style: GoogleFonts.inter(),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: MobilePosColors.darkGreen,
      ),
    );
  }

  double get _subtotal => _cart.fold(0.0, (sum, line) => sum + line.total);
  double get _discountAmount {
    if (_discountMode == DiscountMode.percentage) {
      return _subtotal * (_discountPercent / 100);
    } else {
      return _discountFlat.clamp(0.0, _subtotal);
    }
  }

  double get _taxableAmount =>
      (_subtotal - _discountAmount).clamp(0.0, double.infinity);
  double get _gstAmount => _taxableAmount * _gstRate;
  double get _rawTotal =>
      (_taxableAmount + _gstAmount - (_ptsRedeemed * _pointValue))
          .clamp(0.0, double.infinity);

  int _computeAllocatedPoints(PosState posState) {
    final ls = posState.loyaltySettings;
    if (!ls.enabled || _cart.isEmpty || _selectedCustomer.isWalkIn) return 0;
    final eligibleBase =
        ls.excludeTaxFromPoints ? _taxableAmount : (_taxableAmount + _gstAmount);
    if (eligibleBase < ls.minOrderSpend || eligibleBase <= 0) return 0;
    final divisor = ls.rsPer1Point > 0 ? ls.rsPer1Point : 100.0;
    final raw = eligibleBase / divisor;
    final pts = ls.roundDownPoints ? raw.floor() : raw.round();
    if (ls.maxPointsPerOrder > 0 && pts > ls.maxPointsPerOrder) {
      return ls.maxPointsPerOrder;
    }
    return pts < 0 ? 0 : pts;
  }

  int _computeMaxRedeemablePoints(PosState posState) {
    final ls = posState.loyaltySettings;
    if (!ls.enabled || _selectedCustomer.isWalkIn || _cart.isEmpty) return 0;
    final avail = _selectedCustomer.loyaltyPoints;
    if (avail <= 0) return 0;
    var cap = avail;
    if (ls.maxClaimPercent > 0 && ls.maxClaimPercent < 100) {
      final byPct = (avail * (ls.maxClaimPercent / 100.0)).floor();
      if (byPct < cap) cap = byPct;
    }
    final billBeforeRedeem = (_taxableAmount + _gstAmount).roundToDouble();
    if (billBeforeRedeem > 0 && ls.pointValue > 0) {
      final maxDisc = billBeforeRedeem * (ls.maxClaimPercent / 100.0);
      final byBill = (maxDisc / ls.pointValue).floor();
      if (byBill < cap) cap = byBill;
    }
    if (ls.maxPointsPerOrder > 0 && ls.maxPointsPerOrder < cap) {
      cap = ls.maxPointsPerOrder;
    }
    return cap < 0 ? 0 : cap;
  }
  double get _payableAmount => _rawTotal.roundToDouble();

  int get _cartItemCount => _cart.fold(0, (sum, item) => sum + item.quantity);

  List<MobilePosProduct> get _filteredProducts {
    return _products.where((p) {
      final matchesSearch =
          _searchQuery.isEmpty ||
          p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          p.sku.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          p.category.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesCategory =
          _selectedCategory == 'All' ||
          p.category.toLowerCase() == _selectedCategory.toLowerCase();

      return matchesSearch && matchesCategory;
    }).toList();
  }

  // ═════════════════════════════════════════════════════════════════
  // MODAL SHEETS TRIGGERS
  // ═════════════════════════════════════════════════════════════════
  Future<void> _refreshPosSection() async {
    final notifier = ref.read(posStateProvider.notifier);
    await notifier.refreshAll();
    final whId = ref.read(posStateProvider).selectedWarehouseId;
    if (whId.isNotEmpty) {
      await notifier.selectWarehouse(whId);
    }
    if (!mounted) return;
    setState(() {
      _syncFromPosState(ref.read(posStateProvider));
    });
    _syncHeaderProvider();
  }

  void _openCartSheet() {
    final posState = ref.read(posStateProvider);
    final earnedPts = _computeAllocatedPoints(posState);
    final maxRedeemPts = _computeMaxRedeemablePoints(posState);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MobileCartSheet(
        cart: _cart,
        customer: _selectedCustomer,
        discountPercent: _discountPercent,
        discountFlat: _discountFlat,
        discountMode: _discountMode,
        gstRate: _gstRate,
        ptsRedeemed: _ptsRedeemed,
        ptsEarned: earnedPts.toDouble(),
        loyaltyEnabled: posState.loyaltySettings.enabled,
        pointValue: posState.loyaltySettings.pointValue,
        maxRedeemablePoints: maxRedeemPts,
        onIncrement: _incrementCartItem,
        onDecrement: _decrementCartItem,
        onRemove: _removeCartItem,
        onClearCart: _clearCart,
        onHoldCart: _holdCart,
        onUpdateDiscount: (mode, val) {
          setState(() {
            _discountMode = mode;
            if (mode == DiscountMode.percentage) {
              _discountPercent = val;
            } else {
              _discountFlat = val;
            }
          });
        },
        onUpdateGstRate: (rate) => setState(() => _gstRate = rate),
        onUpdateRedeemedPoints: (pts) {
          setState(() => _ptsRedeemed = pts.toDouble());
          ref.read(posStateProvider.notifier).setLoyaltyPointsRedeemed(pts);
        },
        onProceedToPayment: _openPaymentSheet,
      ),
    );
  }

  void _openPaymentSheet() {
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cart is empty. Add products before payment.',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: MobilePosColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MobilePaymentSheet(
        payableAmount: _payableAmount,
        customer: _selectedCustomer,
        cart: _cart,
        onPaymentCompleted: (sale) async {
          _syncCartToProvider();
          final notifier = ref.read(posStateProvider.notifier);
          notifier.setDiscount(
            isPercent: _discountMode == DiscountMode.percentage,
            value: _discountMode == DiscountMode.percentage
                ? _discountPercent
                : _discountFlat,
          );
          notifier.setLoyaltyPointsRedeemed(_ptsRedeemed.toInt());
          try {
            await notifier.checkout(
              paymentMode: sale.paymentMode.split(' ').first.toUpperCase(),
            );
          } catch (e) {
            debugPrint('[MOBILE POS] Checkout API sync error: $e');
          }
          if (!mounted) return;
          setState(() {
            _salesHistory.insert(0, sale);
            _cart.clear();
            _discountPercent = 0.0;
            _discountFlat = 0.0;
            _ptsRedeemed = 0.0;
            _syncFromPosState(ref.read(posStateProvider));
          });
        },
      ),
    );
  }

  Future<void> _openSalesHistory() async {
    await ref.read(posStateProvider.notifier).loadOrders();
    if (!mounted) return;
    setState(() {
      _syncFromPosState(ref.read(posStateProvider));
    });
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MobileHistorySheet(salesHistory: _salesHistory),
    );
  }

  void _openHeldCarts() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MobileHeldCartsSheet(
        heldCarts: _heldCarts,
        onRestoreCart: _restoreHeldCart,
        onDiscardCart: (held) {
          ref.read(posStateProvider.notifier).deleteHeldCart(held.id);
          setState(() => _heldCarts.remove(held));
          _syncHeaderProvider();
        },
      ),
    );
  }

  void _openQuickAddProduct() async {
    await showDialog(
      context: context,
      builder: (context) => const QuickRegisterItemDialog(),
    );
    if (mounted) {
      ref.read(posStateProvider.notifier).loadCatalog();
    }
  }

  void _openPosSettings() {
    final posSettings = ref.read(posStateProvider).settings;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => PosSystemSettingsDialog(
        initialSettings: posSettings,
        onSave: (updated) async {
          final messenger = ScaffoldMessenger.of(context);
          await ref.read(posStateProvider.notifier).saveSettings(updated);
          messenger.showSnackBar(
            const SnackBar(
              content: Text('POS System Settings saved.'),
              backgroundColor: Color(0xFF2563EB),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════
  // PRODUCT STOCK MANAGEMENT & ACTIONS (Mobile Android + iOS Only)
  // ═════════════════════════════════════════════════════════════════
  Future<bool> _handleStockAdjustment({
    required MobilePosProduct product,
    required MobileStockAdjustmentType type,
    required int quantity,
    required String reason,
    required String warehouse,
  }) async {
    final posState = ref.read(posStateProvider);
    final match = posState.products.where((p) => p.id == product.id);
    if (match.isNotEmpty) {
      try {
        await ref.read(posStateProvider.notifier).adjustProductStock(
              product: match.first,
              adjustmentType: type == MobileStockAdjustmentType.increase
                  ? 'increase'
                  : 'decrease',
              quantity: quantity,
              reason: reason,
            );
      } catch (e) {
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stock adjustment failed: $e'),
            backgroundColor: MobilePosColors.danger,
          ),
        );
        return false;
      }
    }

    if (!mounted) return false;

    if (type == MobileStockAdjustmentType.increase) {
      setState(() {
        product.stock += quantity;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added $quantity ${product.unit} to "${product.name}". Total stock is now ${product.stock} ${product.unit} ($warehouse).',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: MobilePosColors.primaryGreen,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 2500),
        ),
      );
    } else {
      if (quantity > product.stock) {
        return false;
      }
      setState(() {
        product.stock -= quantity;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Deducted $quantity ${product.unit} from "${product.name}". Total stock is now ${product.stock} ${product.unit} ($warehouse).',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: const Color(0xFFEA580C),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 2500),
        ),
      );

      // Revalidate active cart: warn if cart quantity exceeds newly available stock
      final inCartIndex =
          _cart.indexWhere((item) => item.product.id == product.id);
      if (inCartIndex >= 0) {
        final cartItem = _cart[inCartIndex];
        if (cartItem.quantity > product.stock) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Notice: Cart has ${cartItem.quantity} of "${product.name}", exceeding updated stock (${product.stock} ${product.unit}). Please review your cart.',
                style: GoogleFonts.inter(),
              ),
              backgroundColor: MobilePosColors.warning,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
    return true;
  }

  void _openIncreaseStockSheet(MobilePosProduct product) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MobileStockAdjustmentSheet(
        product: product,
        warehouse: _selectedWarehouse,
        type: MobileStockAdjustmentType.increase,
        onConfirm: ({
          required int quantity,
          required String reason,
          required String warehouse,
        }) =>
            _handleStockAdjustment(
          product: product,
          type: MobileStockAdjustmentType.increase,
          quantity: quantity,
          reason: reason,
          warehouse: warehouse,
        ),
      ),
    );
  }

  void _openDecreaseStockSheet(MobilePosProduct product) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MobileStockAdjustmentSheet(
        product: product,
        warehouse: _selectedWarehouse,
        type: MobileStockAdjustmentType.decrease,
        onConfirm: ({
          required int quantity,
          required String reason,
          required String warehouse,
        }) =>
            _handleStockAdjustment(
          product: product,
          type: MobileStockAdjustmentType.decrease,
          quantity: quantity,
          reason: reason,
          warehouse: warehouse,
        ),
      ),
    );
  }

  void _openEditProductSheet(MobilePosProduct product) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MobileEditProductSheet(
        product: product,
        categories: _categories,
        onSave: ({
          required String name,
          required double price,
          required int stock,
          required String category,
        }) async {
          await Future.delayed(const Duration(milliseconds: 300));
          if (!mounted) return false;

          setState(() {
            final idx = _products.indexWhere((p) => p.id == product.id);
            if (idx >= 0) {
              _products[idx] = product.copyWith(
                name: name,
                price: price,
                stock: stock,
                category: category,
              );
            }
            // Update item in cart if present
            final cartIdx =
                _cart.indexWhere((c) => c.product.id == product.id);
            if (cartIdx >= 0 && idx >= 0) {
              _cart[cartIdx] = MobileCartItem(
                product: _products[idx],
                quantity: _cart[cartIdx].quantity,
              );
            }
          });

          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Product "$name" updated successfully'),
              backgroundColor: MobilePosColors.primaryGreen,
              behavior: SnackBarBehavior.floating,
            ),
          );
          return true;
        },
      ),
    );
  }

  void _confirmDeleteProduct(MobilePosProduct product) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: MobilePosColors.dangerLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                LucideIcons.trash2,
                color: MobilePosColors.danger,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete Product?',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: MobilePosColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to remove "${product.name}" from the catalogue? It will also be removed from any active cart.',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: MobilePosColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: MobilePosColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _products.removeWhere((p) => p.id == product.id);
                _cart.removeWhere((c) => c.product.id == product.id);
              });
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Item "${product.name}" deleted from catalog'),
                  backgroundColor: MobilePosColors.danger,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: MobilePosColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.inter(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final posState = ref.watch(posStateProvider);
    _syncFromPosState(posState);

    final headerState = ref.watch(mobilePosHeaderProvider);
    if (headerState.selectedWarehouse != _selectedWarehouse ||
        headerState.heldCartsCount != _heldCarts.length ||
        headerState.onOpenWarehousePicker == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncHeaderProvider();
      });
    }

    return Scaffold(
      backgroundColor: MobilePosColors.surfaceBg,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                // 1. Customer Summary / Selector Bar
                MobileCustomerBar(
                  currentCustomer: _selectedCustomer,
                  customers: _customers,
                  onSelectCustomer: (c) {
                    final posState = ref.read(posStateProvider);
                    final match = posState.customers.where((x) => x.id == c.id);
                    ref
                        .read(posStateProvider.notifier)
                        .selectCustomer(match.isNotEmpty ? match.first : null);
                    setState(() => _selectedCustomer = c);
                  },
                  onRegisterCustomer: (newC) async {
                    try {
                      final created = await ref
                          .read(posStateProvider.notifier)
                          .registerCustomer(
                            name: newC.name,
                            phone: newC.phone,
                            email: newC.email,
                            gstin: newC.gstin,
                          );
                      if (!mounted) return;
                      setState(() {
                        final mapped = _toMobileCustomer(created);
                        _customers.insert(0, mapped);
                        _selectedCustomer = mapped;
                      });
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to add customer: $e'),
                          backgroundColor: MobilePosColors.danger,
                        ),
                      );
                    }
                  },
                ),

                // 2. Search & Compact Category Selector Row
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                  child: Row(
                    children: [
                      // Reduced length search bar
                      Expanded(
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: MobilePosColors.surfaceBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: MobilePosColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.search,
                                size: 15,
                                color: MobilePosColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchCtrl,
                                  onChanged: (val) => setState(() {
                                    _searchQuery = val;
                                    _productPage = 0;
                                  }),
                                  style: GoogleFonts.inter(fontSize: 12),
                                  decoration: InputDecoration(
                                    hintText: 'Search product or SKU...',
                                    hintStyle: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      color: MobilePosColors.textMuted,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    disabledBorder: InputBorder.none,
                                    errorBorder: InputBorder.none,
                                    focusedErrorBorder: InputBorder.none,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              if (_searchQuery.isNotEmpty)
                                InkWell(
                                  onTap: () => setState(() {
                                    _searchCtrl.clear();
                                    _searchQuery = '';
                                    _productPage = 0;
                                  }),
                                  child: const Icon(
                                    LucideIcons.xCircle,
                                    size: 15,
                                    color: MobilePosColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Category icon button to the right of search bar
                      PopupMenuButton<String>(
                        tooltip: 'Filter Category',
                        initialValue: _selectedCategory,
                        position: PopupMenuPosition.under,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        color: Colors.white,
                        elevation: 6,
                        onSelected: (cat) => setState(() {
                          _selectedCategory = cat;
                          _productPage = 0;
                        }),
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _selectedCategory != 'All'
                                ? MobilePosColors.lightGreen
                                : MobilePosColors.surfaceBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _selectedCategory != 'All'
                                  ? MobilePosColors.primaryGreen
                                  : MobilePosColors.border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.layoutGrid,
                                size: 16,
                                color: _selectedCategory != 'All'
                                    ? MobilePosColors.primaryGreen
                                    : MobilePosColors.textSecondary,
                              ),
                              if (_selectedCategory != 'All') ...[
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 80),
                                  child: Text(
                                    _selectedCategory,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: MobilePosColors.primaryGreen,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 2),
                              Icon(
                                LucideIcons.chevronDown,
                                size: 12,
                                color: _selectedCategory != 'All'
                                    ? MobilePosColors.primaryGreen
                                    : MobilePosColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                        itemBuilder: (ctx) => _categories.map((cat) {
                          final isSel = _selectedCategory == cat;
                          return PopupMenuItem<String>(
                            value: cat,
                            height: 38,
                            child: Row(
                              children: [
                                Icon(
                                  cat == 'All'
                                      ? LucideIcons.layers
                                      : LucideIcons.tag,
                                  size: 14,
                                  color: isSel
                                      ? MobilePosColors.primaryGreen
                                      : MobilePosColors.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    cat,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: isSel
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: isSel
                                          ? MobilePosColors.primaryGreen
                                          : MobilePosColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (isSel)
                                  const Icon(
                                    LucideIcons.check,
                                    size: 15,
                                    color: MobilePosColors.primaryGreen,
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),

                // 3. Products Catalogue Grid (3 in a row on mobile phones)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final crossAxisCount = width >= 800
                          ? 5
                          : (width >= 600 ? 4 : 3);
                      final childAspectRatio = width < 360
                          ? 0.68
                          : (width < 420 ? 0.71 : 0.75);

                      if (_filteredProducts.isEmpty) {
                        return NotificationListener<ScrollNotification>(
                          onNotification: (_) => true,
                          child: RefreshIndicator(
                          color: MobilePosColors.primaryGreen,
                          backgroundColor: Colors.white,
                          onRefresh: _refreshPosSection,
                          child: LayoutBuilder(
                            builder: (ctx, emptyConstraints) =>
                                SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: emptyConstraints.maxHeight,
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        LucideIcons.packageX,
                                        size: 44,
                                        color: MobilePosColors.textMuted,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'No products found',
                                        style: GoogleFonts.inter(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: MobilePosColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Try a different search query or category filter',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: MobilePosColors.textSecondary,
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
                      }

                      final bottomBarOffset = bottomInset > 0
                          ? (bottomInset * 0.35).clamp(2.0, 6.0)
                          : 4.0;
                      final filtered = _filteredProducts;
                      final pagedProducts = PosProductPaginationBar.paginate(
                        filtered,
                        _productPage,
                      );

                      return NotificationListener<ScrollNotification>(
                        onNotification: (_) => true,
                        child: RefreshIndicator(
                          color: MobilePosColors.primaryGreen,
                          backgroundColor: Colors.white,
                          onRefresh: _refreshPosSection,
                        child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                    childAspectRatio: childAspectRatio,
                                  ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final product = pagedProducts[index];
                                  final inCartQty = _getCartQuantity(
                                    product.id,
                                  );
                                  final cartIndex = _cart.indexWhere(
                                    (l) => l.product.id == product.id,
                                  );

                                  return MobileProductCard(
                                    product: product,
                                    cartQuantity: inCartQty,
                                    onAddToCart: () => _addToCart(product),
                                    onIncrement: cartIndex >= 0
                                        ? () => _incrementCartItem(cartIndex)
                                        : null,
                                    onDecrement: cartIndex >= 0
                                        ? () => _decrementCartItem(cartIndex)
                                        : null,
                                    onIncreaseStock: () =>
                                        _openIncreaseStockSheet(product),
                                    onDecreaseStock: () =>
                                        _openDecreaseStockSheet(product),
                                    onEditItem: () =>
                                        _openEditProductSheet(product),
                                    onDeleteItem: () =>
                                        _confirmDeleteProduct(product),
                                  );
                                },
                                childCount: pagedProducts.length,
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              10,
                              0,
                              10,
                              _cart.isNotEmpty
                                  ? (154 + bottomBarOffset)
                                  : (80 + bottomBarOffset),
                            ),
                            sliver: SliverToBoxAdapter(
                              child: PosProductPaginationBar(
                                totalItems: filtered.length,
                                currentPage: _productPage,
                                compact: true,
                                onPageChanged: (page) =>
                                    setState(() => _productPage = page),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    );
                    },
                  ),
                ),
              ],
            ),

            // 5. Compact Floating "View Cart" Action Badge (Docked efficiently on the right side)
            if (_cart.isNotEmpty)
              Positioned(
                right: 16,
                bottom:
                    74 +
                    (bottomInset > 0
                        ? (bottomInset * 0.35).clamp(2.0, 6.0)
                        : 4.0),
                child: Material(
                  elevation: 8,
                  shadowColor: MobilePosColors.primaryGreen.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  color: MobilePosColors.primaryGreen,
                  child: InkWell(
                    onTap: _openCartSheet,
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1.2,
                        ),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF1E7E44),
                            Color(0xFF14532D),
                          ],
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Badge(
                            label: Text(
                              '$_cartItemCount',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            backgroundColor: const Color(0xFFEF4444),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.shoppingBag,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '₹${formatIndianCurrency(_payableAmount)}',
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              Text(
                                'View Cart',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            LucideIcons.chevronRight,
                            size: 14,
                            color: Colors.white70,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
