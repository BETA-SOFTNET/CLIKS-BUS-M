import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../pos/models/pos_models.dart'
    show PosHeldCartModel, PosOrderModel, PosProductModel;
import '../pos/providers/pos_state_provider.dart';
import '../widgets/pos_barcode_scanner_dialog.dart';
import '../widgets/pos_modals.dart';
import '../widgets/pos_settings_dialog.dart';
import '../../customer_view/pages/customer_home_page.dart';

class _PosProductItem {
  final String id;
  String name;
  String sku;
  String category;
  double price;
  int stock;
  String? imageUrl;
  final String unit;
  final PosProductModel? model;

  _PosProductItem({
    required this.id,
    required this.name,
    required this.sku,
    required this.category,
    required this.price,
    required this.stock,
    this.imageUrl,
    this.unit = 'PCS',
    this.model,
  });

  factory _PosProductItem.fromModel(PosProductModel m) => _PosProductItem(
        id: m.id,
        name: m.name,
        sku: m.sku.isNotEmpty
            ? m.sku
            : (m.barcode.isNotEmpty ? m.barcode : 'SKU: ${m.id}'),
        category: m.category,
        price: m.sellingPrice,
        stock: m.stockQuantity,
        imageUrl: m.imageUrl,
        unit: m.unit,
        model: m,
      );
}

class _PosCartLine {
  final _PosProductItem product;
  int quantity;

  _PosCartLine({
    required this.product,
    this.quantity = 1,
  });

  double get total => product.price * quantity;
}

class MacOsPosPage extends ConsumerStatefulWidget {
  const MacOsPosPage({super.key});

  @override
  ConsumerState<MacOsPosPage> createState() => _MacOsPosPageState();
}

class _MacOsPosPageState extends ConsumerState<MacOsPosPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _selectedWarehouse = 'Warehouse';

  // Filter & Sort state matching screenshot features
  String _sortMode = 'none'; // 'none', 'alphabetAZ', 'alphabetZA', 'codeAsc', 'codeDesc'
  String _searchField = 'all'; // 'all', 'name', 'code'
  String _selectedLetter = 'All'; // 'All', 'A' ... 'Z'
  final LayerLink _filterLayerLink = LayerLink();
  OverlayEntry? _filterOverlayEntry;

  // Customer state
  final TextEditingController _customerSearchCtrl = TextEditingController();
  bool _showCustomerDropdown = false;
  bool _showHeldCartsDropdown = false;

  // Payment modifiers
  final TextEditingController _discountCtrl = TextEditingController();
  final TextEditingController _redeemPtsCtrl = TextEditingController();
  bool _paymentSummaryExpanded = true;

  PosState get _posState => ref.read(posStateProvider);

  List<PosRegisteredCustomer> get _customers => _posState.customers
      .map(
        (c) => PosRegisteredCustomer(
          id: c.id,
          custCode: c.custCode,
          name: c.name,
          phone: c.phone,
          email: c.email,
          gstin: c.gstin,
          points: c.pointsBalance,
          creditHeld: c.outstandingBalance,
          creditLimit: c.creditLimit,
        ),
      )
      .toList();

  PosRegisteredCustomer? get _selectedCustomer {
    final c = _posState.selectedCustomer;
    if (c == null) return null;
    return PosRegisteredCustomer(
      id: c.id,
      custCode: c.custCode,
      name: c.name,
      phone: c.phone,
      email: c.email,
      gstin: c.gstin,
      points: c.pointsBalance,
      creditHeld: c.outstandingBalance,
      creditLimit: c.creditLimit,
    );
  }

  bool get _isDiscountPercent => _posState.isDiscountPercent;
  double get _discountValue => _posState.discountValue;
  double get _gstRate => (_posState.customGstRatePercent ?? 18.0) / 100.0;
  double get _ptsRedeemed => _posState.loyaltyPointsRedeemed.toDouble();
  PosSystemSettings get _posSettings => _posState.settings;
  bool get _hasHeldCart => _posState.heldCarts.isNotEmpty;

  List<_PosProductItem> get _products => _posState.products
      .map(
        (m) => _PosProductItem(
          id: m.id,
          name: m.name,
          sku: m.sku.isNotEmpty
              ? m.sku
              : (m.barcode.isNotEmpty ? m.barcode : 'SKU: ${m.id}'),
          category: m.category,
          price: m.sellingPrice,
          stock: _posState.effectiveStock(m),
          imageUrl: m.imageUrl,
          unit: m.unit,
          model: m,
        ),
      )
      .toList();

  List<_PosCartLine> get _cart => _posState.cart
      .map(
        (line) => _PosCartLine(
          product: _PosProductItem.fromModel(line.product),
          quantity: line.quantity,
        ),
      )
      .toList();

  PosOrderRecord _toOrderRecord(PosOrderModel o) {
    final raw = o.subtotal - o.discountAmount + o.taxTotal;
    return PosOrderRecord(
      billNo: o.orderNumber.isNotEmpty ? o.orderNumber : o.id,
      createdAt: o.createdAt,
      customerName: o.customerName,
      billedBy: _posState.accountKey.isNotEmpty ? _posState.accountKey : 'Cashier',
      paymentMode: o.paymentMode,
      subtotal: o.subtotal,
      gstAmount: o.taxTotal,
      roundOff: o.grandTotal - raw,
      totalAmount: o.grandTotal,
      items: o.items
          .map(
            (item) => PosOrderLine(
              name: item.name,
              qty: item.qty,
              unit: 'PCS',
              price: item.rate,
              gstPercent: item.gstRate,
            ),
          )
          .toList(),
    );
  }

  List<PosOrderRecord> get _orderHistory =>
      _posState.orders.map(_toOrderRecord).toList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(posStateProvider.notifier).initializeIfNeeded();
      }
    });
  }

  @override
  void dispose() {
    _closeFilterPopup();
    _searchController.dispose();
    _customerSearchCtrl.dispose();
    _discountCtrl.dispose();
    _redeemPtsCtrl.dispose();
    super.dispose();
  }

  int _getCartQuantity(String productId) {
    return _posState.cartQuantityFor(productId);
  }

  int _getAvailableStock(_PosProductItem product) {
    final inCart = _getCartQuantity(product.id);
    final available = product.stock - inCart;
    return available < 0 ? 0 : available;
  }

  void _addToCart(_PosProductItem product) {
    final model = product.model;
    if (model == null) return;
    final err = ref.read(posStateProvider.notifier).addToCart(model);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err, style: GoogleFonts.inter()),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
    }
  }

  void _incrementCartItem(int index) {
    final err = ref.read(posStateProvider.notifier).incrementCart(index);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err, style: GoogleFonts.inter()),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
    }
  }

  void _decrementCartItem(int index) {
    ref.read(posStateProvider.notifier).decrementCart(index);
  }

  void _removeCartItem(int index) {
    ref.read(posStateProvider.notifier).removeCartItem(index);
  }

  void _clearCart() {
    ref.read(posStateProvider.notifier).clearCart();
    _discountCtrl.clear();
  }

  // ─── INCREASE STOCK MODAL (Matching Screenshot) ───
  void _showIncreaseStockDialog(_PosProductItem product) {
    final qtyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Increase Stock',
                      style: GoogleFonts.inter(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.of(ctx).pop(),
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(LucideIcons.x, size: 17, color: Color(0xFF9CA3AF)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E7EB), width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PRODUCT',
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF6B7280),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        product.name,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            'Current Stock: ',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                          Text(
                            '${product.stock}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF16A34A),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      'Quantity to Add',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '*',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFD1D5DB)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF111827)),
                          decoration: InputDecoration(
                            hintText: 'e.g. 20',
                            hintStyle: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF9CA3AF)),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),
                      ),
                      Container(
                        width: 28,
                        decoration: const BoxDecoration(
                          border: Border(left: BorderSide(color: Color(0xFFE5E7EB))),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            InkWell(
                              onTap: () {
                                final cur = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                qtyCtrl.text = '${cur + 1}';
                              },
                              child: const SizedBox(
                                height: 18,
                                child: Center(
                                  child: Icon(LucideIcons.chevronUp, size: 13, color: Color(0xFF4B5563)),
                                ),
                              ),
                            ),
                            const Divider(height: 1, color: Color(0xFFE5E7EB)),
                            InkWell(
                              onTap: () {
                                final cur = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                if (cur > 1) {
                                  qtyCtrl.text = '${cur - 1}';
                                }
                              },
                              child: const SizedBox(
                                height: 18,
                                child: Center(
                                  child: Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF4B5563)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFD1D5DB)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF374151),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () async {
                        final addQty = int.tryParse(qtyCtrl.text.trim());
                        if (addQty == null || addQty <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Please enter a valid quantity greater than 0',
                                style: GoogleFonts.inter(),
                              ),
                              backgroundColor: const Color(0xFFDC2626),
                              behavior: SnackBarBehavior.floating,
                              width: 380,
                            ),
                          );
                          return;
                        }
                        final model = product.model;
                        if (model == null) return;
                        final messenger = ScaffoldMessenger.of(context);
                        final nav = Navigator.of(ctx);
                        try {
                          await ref.read(posStateProvider.notifier).adjustProductStock(
                                product: model,
                                adjustmentType: 'IN',
                                quantity: addQty,
                              );
                          if (ctx.mounted) nav.pop();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                'Added $addQty ${product.unit} to "${product.name}".',
                                style: GoogleFonts.inter(),
                              ),
                              backgroundColor: const Color(0xFF16A34A),
                              duration: const Duration(milliseconds: 1800),
                              behavior: SnackBarBehavior.floating,
                              width: 400,
                            ),
                          );
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Stock update failed: $e', style: GoogleFonts.inter()),
                              backgroundColor: const Color(0xFFDC2626),
                              behavior: SnackBarBehavior.floating,
                              width: 400,
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                      ),
                      child: Text(
                        'Add Stock',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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

  // ─── DECREASE STOCK MODAL ───
  void _showDecreaseStockDialog(_PosProductItem product) {
    final qtyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Decrease Stock',
                      style: GoogleFonts.inter(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.of(ctx).pop(),
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(LucideIcons.x, size: 17, color: Color(0xFF9CA3AF)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E7EB), width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PRODUCT',
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF6B7280),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        product.name,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            'Current Stock: ',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                          Text(
                            '${product.stock}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFEA580C),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      'Quantity to Deduct',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '*',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFD1D5DB)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF111827)),
                          decoration: InputDecoration(
                            hintText: 'e.g. 5',
                            hintStyle: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF9CA3AF)),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),
                      ),
                      Container(
                        width: 28,
                        decoration: const BoxDecoration(
                          border: Border(left: BorderSide(color: Color(0xFFE5E7EB))),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            InkWell(
                              onTap: () {
                                final cur = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                qtyCtrl.text = '${cur + 1}';
                              },
                              child: const SizedBox(
                                height: 18,
                                child: Center(
                                  child: Icon(LucideIcons.chevronUp, size: 13, color: Color(0xFF4B5563)),
                                ),
                              ),
                            ),
                            const Divider(height: 1, color: Color(0xFFE5E7EB)),
                            InkWell(
                              onTap: () {
                                final cur = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                if (cur > 1) {
                                  qtyCtrl.text = '${cur - 1}';
                                }
                              },
                              child: const SizedBox(
                                height: 18,
                                child: Center(
                                  child: Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF4B5563)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFD1D5DB)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF374151),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () async {
                        final deductQty = int.tryParse(qtyCtrl.text.trim());
                        if (deductQty == null || deductQty <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Please enter a valid quantity greater than 0', style: GoogleFonts.inter()),
                              backgroundColor: const Color(0xFFDC2626),
                              behavior: SnackBarBehavior.floating,
                              width: 380,
                            ),
                          );
                          return;
                        }
                        if (deductQty > product.stock) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Cannot deduct $deductQty ${product.unit}. Current stock is only ${product.stock} ${product.unit}.', style: GoogleFonts.inter()),
                              backgroundColor: const Color(0xFFDC2626),
                              behavior: SnackBarBehavior.floating,
                              width: 380,
                            ),
                          );
                          return;
                        }
                        final model = product.model;
                        if (model == null) return;
                        final messenger = ScaffoldMessenger.of(context);
                        final nav = Navigator.of(ctx);
                        try {
                          await ref.read(posStateProvider.notifier).adjustProductStock(
                                product: model,
                                adjustmentType: 'OUT',
                                quantity: deductQty,
                              );
                          if (ctx.mounted) nav.pop();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Deducted $deductQty ${product.unit} from "${product.name}".', style: GoogleFonts.inter()),
                              backgroundColor: const Color(0xFFEA580C),
                              duration: const Duration(milliseconds: 1800),
                              behavior: SnackBarBehavior.floating,
                              width: 400,
                            ),
                          );
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Stock update failed: $e', style: GoogleFonts.inter()),
                              backgroundColor: const Color(0xFFDC2626),
                              behavior: SnackBarBehavior.floating,
                              width: 400,
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEA580C),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                      ),
                      child: Text(
                        'Deduct Stock',
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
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

  void _deleteProduct(_PosProductItem product) {
    final idx = _cart.indexWhere((line) => line.product.id == product.id);
    if (idx >= 0) {
      ref.read(posStateProvider.notifier).removeCartItem(idx);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${product.name}" from active cart. Manage catalog deletion in Inventory → Products.'),
        duration: const Duration(milliseconds: 2200),
        behavior: SnackBarBehavior.floating,
        width: 420,
      ),
    );
  }

  void _showEditProductDialog(_PosProductItem product) {
    final nameCtrl = TextEditingController(text: product.name);
    final priceCtrl = TextEditingController(text: product.price.toStringAsFixed(2));
    final stockCtrl = TextEditingController(text: product.stock.toString());

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(LucideIcons.penSquare, color: Color(0xFF2563EB), size: 18),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Edit Product Item',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 18, color: Color(0xFF6B7280)),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Product Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563))),
                const SizedBox(height: 6),
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Price (₹)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563))),
                          const SizedBox(height: 6),
                          TextField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Stock (PCS)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563))),
                          const SizedBox(height: 6),
                          TextField(
                            controller: stockCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () async {
                        final newStock = int.tryParse(stockCtrl.text.trim());
                        final model = product.model;
                        if (newStock != null && newStock != product.stock && model != null) {
                          final diff = newStock - product.stock;
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await ref.read(posStateProvider.notifier).adjustProductStock(
                                  product: model,
                                  adjustmentType: diff > 0 ? 'IN' : 'OUT',
                                  quantity: diff.abs(),
                                  reason: 'POS quick stock edit',
                                );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Stock updated via backend.'),
                                backgroundColor: Color(0xFF059669),
                                behavior: SnackBarBehavior.floating,
                                width: 300,
                              ),
                            );
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text('Failed to update stock: $e'),
                                backgroundColor: const Color(0xFFDC2626),
                                behavior: SnackBarBehavior.floating,
                                width: 340,
                              ),
                            );
                          }
                        } else {
                          Navigator.of(ctx).pop();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF135029),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Save Changes'),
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

  void _showQuickAddProductDialog() {
    final nameCtrl = TextEditingController();
    final barcodeCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: '10');
    String selectedCategory = _posState.categories.isNotEmpty
        ? _posState.categories.first.name
        : 'General';
    double selectedGst = 18.0;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final categoryNames = {
            selectedCategory,
            ..._posState.categories.map((c) => c.name),
            'General',
          }.where((e) => e.trim().isNotEmpty).toList();

          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(LucideIcons.packagePlus, color: Color(0xFF059669), size: 18),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Quick Register Product',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(LucideIcons.x, size: 17, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Product Name *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: barcodeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'SKU / Barcode',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedCategory,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: categoryNames
                                .map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setDialogState(() => selectedCategory = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Selling Price (₹) *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: costCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Purchase Price (₹)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: stockCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Opening Stock',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<double>(
                            initialValue: selectedGst,
                            decoration: const InputDecoration(
                              labelText: 'GST %',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: const [0.0, 5.0, 12.0, 18.0, 28.0]
                                .map((g) => DropdownMenuItem(value: g, child: Text('${g.toInt()}% GST')))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setDialogState(() => selectedGst = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isSaving ? null : () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final name = nameCtrl.text.trim();
                                  final price = double.tryParse(priceCtrl.text.trim());
                                  if (name.isEmpty || price == null || price < 0) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Enter a valid product name and selling price.'),
                                        backgroundColor: Color(0xFFDC2626),
                                      ),
                                    );
                                    return;
                                  }
                                  setDialogState(() => isSaving = true);
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    await ref.read(posStateProvider.notifier).quickRegisterProduct(
                                          name: name,
                                          barcode: barcodeCtrl.text.trim(),
                                          category: selectedCategory,
                                          sellingPrice: price,
                                          purchasePrice: double.tryParse(costCtrl.text.trim()) ?? price * 0.8,
                                          gstRate: selectedGst,
                                          stockQuantity: int.tryParse(stockCtrl.text.trim()) ?? 0,
                                        );
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Product "$name" registered.'),
                                        backgroundColor: const Color(0xFF059669),
                                      ),
                                    );
                                  } catch (e) {
                                    setDialogState(() => isSaving = false);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Failed to register product: $e'),
                                        backgroundColor: const Color(0xFFDC2626),
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                          ),
                          child: Text(isSaving ? 'Saving...' : 'Save Product'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  double get _subtotal => _posState.subtotal;
  double get _discountAmount => _posState.discountAmount;
  double get _taxableAmount => _posState.taxableAmount;
  double get _gstAmount => _posState.taxTotal;
  double get _rawTotal => _posState.rawTotal;
  double get _roundOff => _posState.roundOff;
  double get _payableAmount => _posState.payableAmount;

  int get _todayOrdersCount => _posState.todaySummary.orderCount;
  double get _todaySalesTotal => _posState.todaySummary.totalSales;

  void _openPosSettingsDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => PosSystemSettingsDialog(
        initialSettings: _posSettings,
        onSave: (updated) async {
          final messenger = ScaffoldMessenger.of(context);
          await ref.read(posStateProvider.notifier).saveSettings(updated);
          messenger.showSnackBar(
            const SnackBar(
              content: Text('POS System Settings saved.'),
              backgroundColor: Color(0xFF2563EB),
              behavior: SnackBarBehavior.floating,
              width: 300,
            ),
          );
        },
      ),
    );
  }

  void _openBarcodeScannerDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => PosBarcodeScannerDialog(
        onCodeScanned: _handleBarcodeScanned,
      ),
    );
  }

  Future<void> _handleBarcodeScanned(String code) async {
    final q = code.trim();
    if (q.isEmpty) return;

    final matchModel =
        await ref.read(posStateProvider.notifier).findByBarcodeOrQuery(q);

    if (!mounted) return;
    if (matchModel != null) {
      final err = ref.read(posStateProvider.notifier).addToCart(matchModel);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            err ?? 'Scanned "${matchModel.name}" — added to cart.',
          ),
          backgroundColor:
              err != null ? const Color(0xFFDC2626) : const Color(0xFF059669),
          behavior: SnackBarBehavior.floating,
          width: 360,
        ),
      );
    } else {
      setState(() {
        _searchQuery = q;
        _searchController.text = q;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No exact product match for "$code". Filtered catalog.'),
          backgroundColor: const Color(0xFFD97706),
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
    }
  }

  void _openAddCustomerDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => PosAddCustomerDialog(
        existingCustomers: _customers,
        onSelectExisting: (c) {
          final match = _posState.customers
              .where((m) => m.id == c.id || m.phone == c.phone)
              .firstOrNull;
          ref.read(posStateProvider.notifier).selectCustomer(match);
          setState(() => _showCustomerDropdown = false);
        },
        onRegisterNew: (c) async {
          final messenger = ScaffoldMessenger.of(context);
          try {
            await ref.read(posStateProvider.notifier).registerCustomer(
                  name: c.name,
                  phone: c.phone,
                  email: c.email,
                  gstin: c.gstin,
                );
            if (mounted) {
              setState(() => _showCustomerDropdown = false);
            }
            messenger.showSnackBar(
              SnackBar(
                content: Text('Customer "${c.name}" registered.'),
                backgroundColor: const Color(0xFF059669),
                behavior: SnackBarBehavior.floating,
                width: 320,
              ),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(
                content: Text('Failed to register customer: $e'),
                backgroundColor: const Color(0xFFDC2626),
                behavior: SnackBarBehavior.floating,
                width: 360,
              ),
            );
          }
        },
      ),
    );
  }

  Future<void> _toggleHoldCart() async {
    if (_cart.isEmpty) {
      if (_posState.heldCarts.isNotEmpty) {
        setState(() => _showHeldCartsDropdown = !_showHeldCartsDropdown);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Add items to cart before placing on hold.'),
            behavior: SnackBarBehavior.floating,
            width: 340,
          ),
        );
      }
      return;
    }

    final defaultLabel = _posState.activeHeldCartLabel?.isNotEmpty == true
        ? _posState.activeHeldCartLabel!
        : 'Cart #${_posState.heldCarts.length + 1}';
    final labelCtrl = TextEditingController(text: defaultLabel);
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.penLine,
                          size: 18,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                      InkWell(
                        onTap: isSaving ? null : () => Navigator.of(ctx).pop(),
                        borderRadius: BorderRadius.circular(12),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(LucideIcons.x, size: 17, color: Color(0xFF94A3B8)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Input Required',
                    style: GoogleFonts.inter(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Assign a name/label to identify this held cart:',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: labelCtrl,
                    autofocus: true,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: 'e.g. Cart #1',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFF16A34A), width: 1.5),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFF16A34A), width: 1.5),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFF16A34A), width: 1.8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving ? null : () => Navigator.of(ctx).pop(),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF334155),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final label = labelCtrl.text.trim().isEmpty
                                      ? defaultLabel
                                      : labelCtrl.text.trim();
                                  setDialogState(() => isSaving = true);
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    await ref
                                        .read(posStateProvider.notifier)
                                        .holdCurrentCart(label: label);
                                    _discountCtrl.clear();
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    if (mounted) {
                                      setState(() => _showHeldCartsDropdown = false);
                                    }
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Cart "$label" saved to Held Carts.'),
                                        backgroundColor: const Color(0xFF16A34A),
                                        behavior: SnackBarBehavior.floating,
                                        width: 340,
                                      ),
                                    );
                                  } catch (e) {
                                    setDialogState(() => isSaving = false);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Failed to hold cart: $e'),
                                        backgroundColor: const Color(0xFFDC2626),
                                        behavior: SnackBarBehavior.floating,
                                        width: 380,
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            isSaving ? 'Saving...' : 'Confirm',
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showRenameHeldCartDialog(PosHeldCartModel held) async {
    final labelCtrl = TextEditingController(text: held.label);
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rename Held Cart',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: labelCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        final newLabel = labelCtrl.text.trim();
                        if (newLabel.isNotEmpty) {
                          await ref
                              .read(posStateProvider.notifier)
                              .renameHeldCart(held, newLabel);
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Save'),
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

  void _showEditGstDialog() {
    final ctrl = TextEditingController(text: (_gstRate * 100).toStringAsFixed(0));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit GST Rate (%)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'e.g. 18', suffixText: '%'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final pct = double.tryParse(ctrl.text.trim());
              if (pct != null && pct >= 0 && pct <= 40) {
                ref.read(posStateProvider.notifier).setCustomGstRate(pct);
              }
              Navigator.of(ctx).pop();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  void _showProductInfoDialog(_PosProductItem product) {
    final analyticsFuture =
        ref.read(posStateProvider.notifier).getProductAnalytics(product.id);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(product.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Category: ${product.category}', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 4),
            Text(product.sku, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 4),
            Text('Unit Price: ₹${_formatIndianCurrency(product.price)} / ${product.unit}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Available Stock: ${_getAvailableStock(product)} ${product.unit}', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            FutureBuilder(
              future: analyticsFuture,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Text('Loading 30-day sales analytics...', style: TextStyle(fontSize: 12, color: Color(0xFF64748B)));
                }
                if (snap.hasError || !snap.hasData) {
                  return const Text('No 30-day analytics available.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)));
                }
                final a = snap.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('30-Day Performance', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                    const SizedBox(height: 4),
                    Text('Units Sold: ${a.unitsSold}', style: const TextStyle(fontSize: 12)),
                    Text('Revenue: ₹${_formatIndianCurrency(a.revenue)}', style: const TextStyle(fontSize: 12)),
                  ],
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _addToCart(product);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
            child: const Text('Add to Cart'),
          ),
        ],
      ),
    );
  }

  bool get _isFilterActive =>
      _sortMode != 'none' ||
      _searchField != 'all' ||
      _selectedLetter != 'All' ||
      _searchQuery.isNotEmpty ||
      _selectedCategory != 'All';

  List<_PosProductItem> get _filteredProducts {
    var list = _products.where((prod) {
      // 1. Search Query with Field Scope
      bool matchesSearch = true;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        switch (_searchField) {
          case 'name':
            matchesSearch = prod.name.toLowerCase().contains(q);
            break;
          case 'code':
            matchesSearch = prod.sku.toLowerCase().contains(q);
            break;
          default:
            matchesSearch = prod.name.toLowerCase().contains(q) ||
                prod.sku.toLowerCase().contains(q) ||
                prod.category.toLowerCase().contains(q);
        }
      }

      // 2. Category Filter
      final matchesCategory = _selectedCategory == 'All' ||
          prod.category.toLowerCase() == _selectedCategory.toLowerCase();

      // 3. Alphabet Letter Filter
      bool matchesLetter = true;
      if (_selectedLetter != 'All') {
        final firstChar = prod.name.trim().isNotEmpty
            ? prod.name.trim()[0].toUpperCase()
            : '';
        matchesLetter = (firstChar == _selectedLetter);
      }

      return matchesSearch && matchesCategory && matchesLetter;
    }).toList();

    // 4. Sorting logic matching screenshot options
    switch (_sortMode) {
      case 'alphabetAZ':
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case 'alphabetZA':
        list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
        break;
      case 'codeAsc':
        list.sort((a, b) {
          final codeA = a.sku.replaceAll(RegExp(r'^SKU:\s*', caseSensitive: false), '').trim();
          final codeB = b.sku.replaceAll(RegExp(r'^SKU:\s*', caseSensitive: false), '').trim();
          return codeA.compareTo(codeB);
        });
        break;
      case 'codeDesc':
        list.sort((a, b) {
          final codeA = a.sku.replaceAll(RegExp(r'^SKU:\s*', caseSensitive: false), '').trim();
          final codeB = b.sku.replaceAll(RegExp(r'^SKU:\s*', caseSensitive: false), '').trim();
          return codeB.compareTo(codeA);
        });
        break;
      default:
        break;
    }

    return list;
  }

  String _formatIndianCurrency(double amount) {
    final isNegative = amount < 0;
    final absVal = amount.abs();
    final parts = absVal.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 1).split('.');
    String whole = parts[0];
    final dec = parts.length > 1 ? '.${parts[1]}' : '';

    if (whole.length > 3) {
      final lastThree = whole.substring(whole.length - 3);
      final rest = whole.substring(0, whole.length - 3);
      final buffer = StringBuffer();
      for (int i = 0; i < rest.length; i++) {
        if (i > 0 && (rest.length - i) % 2 == 0) {
          buffer.write(',');
        }
        buffer.write(rest[i]);
      }
      whole = '${buffer.toString()},$lastThree';
    }

    return '${isNegative ? '-' : ''}$whole$dec';
  }

  Future<void> _showCheckoutSuccess(String method) async {
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cart is empty. Please add items to checkout.'),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
      return;
    }

    if (method.toUpperCase().contains('CREDIT') && _selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a customer for Credit billing.'),
          backgroundColor: Color(0xFFEA580C),
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      final created = await ref.read(posStateProvider.notifier).checkout(
            paymentMode: method.toUpperCase(),
          );
      _discountCtrl.clear();
      if (!mounted) return;
      _openReceiptDialog(_toOrderRecord(created), clearCartOnNewOrder: false);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Checkout failed: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          width: 400,
        ),
      );
    }
  }

  void _openReceiptDialog(PosOrderRecord order, {bool clearCartOnNewOrder = false}) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => PosThermalReceiptDialog(
        order: order,
        showroomName: _selectedWarehouse == 'Warehouse' ? 'MAIN SHOWROOM' : _selectedWarehouse.toUpperCase(),
        showroomAddress: 'Main Business Hub',
        businessEmail: _selectedCustomer?.email.isNotEmpty == true
            ? _selectedCustomer!.email
            : 'pos@cliksbusiness.com',
        gstin: _selectedCustomer?.gstin.isNotEmpty == true
            ? _selectedCustomer!.gstin
            : 'Not provided',
        onNewOrder: () {
          if (clearCartOnNewOrder) {
            _clearCart();
          }
        },
      ),
    );
  }

  void _launchCustomerSelfOrderingMode() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const CustomerHomePage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  void _showSalesHistoryDialog() {
    ref.read(posStateProvider.notifier).loadOrders();
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (dialogCtx) => Consumer(
        builder: (context, ref, _) {
          final liveOrders =
              ref.watch(posStateProvider).orders.map(_toOrderRecord).toList();
          return PosBarcodeHistoryDialog(
            orders: liveOrders,
            onShowBill: (order) {
              Navigator.of(dialogCtx).pop();
              _openReceiptDialog(order);
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(posStateProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isTwoColumn = constraints.maxWidth >= 1080;

          if (isTwoColumn) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── LEFT: MAIN CATALOG & CONTROLS ───
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeaderCard(),
                        const SizedBox(height: 12),
                        _buildSearchAndFilters(),
                        const SizedBox(height: 12),
                        _buildProductCatalogGrid(constraints.maxWidth - 430),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),

                // ─── RIGHT: CART & PAYMENT PANEL ───
                SizedBox(
                  width: 400,
                  height: constraints.maxHeight,
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: _buildRightCheckoutPanel(isFixedBottom: true),
                  ),
                ),
              ],
            );
          } else {
            // Adaptive stacked layout for narrow window widths to guarantee zero overflow
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderCard(),
                  const SizedBox(height: 12),
                  _buildSearchAndFilters(),
                  const SizedBox(height: 12),
                  _buildProductCatalogGrid(constraints.maxWidth),
                  const SizedBox(height: 20),
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: _buildRightCheckoutPanel(isFixedBottom: false),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            );
          }
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 1. HEADER CARD (Compact & Modern)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF059669),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              LucideIcons.shoppingBag,
              color: Colors.white,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'POS System',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.2,
            ),
          ),
          const Spacer(),
          ElevatedButton.icon(
            onPressed: _showQuickAddProductDialog,
            icon: const Icon(LucideIcons.plus, size: 14),
            label: const Text(
              'Add Product',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              border: Border.all(color: const Color(0xFFA7F3D0)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TODAY ORDERS',
                      style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFF047857), letterSpacing: 0.4),
                    ),
                    Text(
                      '$_todayOrdersCount',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TOTAL SALES',
                      style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFF047857), letterSpacing: 0.4),
                    ),
                    Text(
                      '₹${_formatIndianCurrency(_todaySalesTotal)}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'POS Barcode History',
            child: InkWell(
              onTap: _showSalesHistoryDialog,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(LucideIcons.history, size: 16, color: Color(0xFF475569)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'POS System Settings',
            child: InkWell(
              onTap: _openPosSettingsDialog,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(LucideIcons.settings, size: 16, color: Color(0xFF475569)),
              ),
            ),
          ),
          if (_posSettings.kioskModeEnabled) ...[
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _launchCustomerSelfOrderingMode,
              icon: const Icon(LucideIcons.monitor, size: 14),
              label: const Text(
                'Kiosk',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 2. SEARCH & CURVY CATEGORY FILTERS ROW
  // ═══════════════════════════════════════════════════════════════
  // ═══════════════════════════════════════════════════════════════
  // 2. SEARCH & ADVANCED FILTER / SORT TOOLBAR
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSearchAndFilters() {
    final filtered = _filteredProducts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main Row: Warehouse, Search Bar, Alphabet/Code Filter Button, Categories Dropdown
        Row(
          children: [
            // 1. Warehouse Dropdown
            _buildWarehouseDropdown(),
            const SizedBox(width: 10),

            // 2. Pill-shaped Search bar
            Expanded(
              flex: 4,
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    const Icon(LucideIcons.search, size: 15, color: Color(0xFF9CA3AF)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF111827)),
                        decoration: InputDecoration(
                          hintText: _searchField == 'code'
                              ? 'Search by barcode...'
                              : (_searchField == 'name'
                                  ? 'Search by product name...'
                                  : 'Search item name...'),
                          hintStyle: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF9CA3AF)),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        onChanged: (val) {
                          setState(() {
                            _searchQuery = val;
                          });
                        },
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        child: const Icon(LucideIcons.x, size: 14, color: Color(0xFF9CA3AF)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),

            // 3. Alphabet / Code Filter & Sort Button
            CompositedTransformTarget(
              link: _filterLayerLink,
              child: _buildAlphabetCodeFilterButton(),
            ),
            const SizedBox(width: 10),

            // 4. Curvy Categories Dropdown
            _buildCategoryDropdown(),
          ],
        ),

        // 5. Alphabet Jump Bar (Visible when Alphabet sorting or letter filter is active)
        if (_sortMode == 'alphabetAZ' || _sortMode == 'alphabetZA' || _selectedLetter != 'All') ...[
          _buildAlphabetJumpBar(),
        ],

        // 6. Active Filter Indicator Banner (Visible when any filter or sort is active)
        if (_isFilterActive) ...[
          _buildActiveFilterBanner(filtered.length),
        ],
      ],
    );
  }

  // Alphabet / Code Filter & Sort Button (Matching Screenshot)
  Widget _buildAlphabetCodeFilterButton() {
    final bool isAlphabetActive = _sortMode == 'alphabetAZ' || _sortMode == 'alphabetZA';
    final bool isCodeActive = _sortMode == 'codeAsc' || _sortMode == 'codeDesc' || _searchField == 'code';
    final bool isFilterActive = isAlphabetActive || isCodeActive || _sortMode != 'none' || _searchField != 'all';

    String label = 'Alphabet / Code';
    IconData icon = LucideIcons.slidersHorizontal;

    if (_sortMode == 'alphabetAZ') {
      label = 'Alphabet (A-Z)';
      icon = LucideIcons.arrowDownUp;
    } else if (_sortMode == 'alphabetZA') {
      label = 'Alphabet (Z-A)';
      icon = LucideIcons.arrowDownUp;
    } else if (isCodeActive) {
      label = 'Code Filter';
      icon = LucideIcons.slidersHorizontal;
    } else if (_searchField == 'name') {
      label = 'Name Filter';
      icon = LucideIcons.arrowDownUp;
    }

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: isFilterActive ? const Color(0xFFF0FDF4) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isFilterActive ? const Color(0xFF16A34A) : const Color(0xFFE5E7EB),
          width: isFilterActive ? 1.5 : 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _toggleFilterPopup,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: isFilterActive ? const Color(0xFF16A34A) : const Color(0xFF1E293B),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isFilterActive ? const Color(0xFF166534) : const Color(0xFF1E293B),
                  ),
                ),
                if (isFilterActive) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () {
                      setState(() {
                        _sortMode = 'none';
                        _searchField = 'all';
                        _selectedLetter = 'All';
                      });
                      _closeFilterPopup();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Color(0xFFDCFCE7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(LucideIcons.x, size: 11, color: Color(0xFF166534)),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.chevronDown,
                  size: 13,
                  color: isFilterActive ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Curvy Category Dropdown (Replacing old horizontal list)
  Widget _buildCategoryDropdown() {
    final dynamicNames = _posState.categories
        .map((c) => c.name.trim())
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList();
    final categories = ['All Categories', ...dynamicNames];
    final displayLabel = _selectedCategory == 'All' ? 'All Categories' : _selectedCategory;
    final bool isSelected = _selectedCategory != 'All';

    return PopupMenuButton<String>(
      onSelected: (val) {
        final nextCat = val == 'All Categories' ? 'All' : val;
        setState(() {
          _selectedCategory = nextCat;
        });
        ref.read(posStateProvider.notifier).loadCatalog(
              search: _searchQuery,
              category: nextCat == 'All' ? '' : nextCat,
            );
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 8,
      itemBuilder: (context) => categories.map((cat) {
        final isItemActive = (_selectedCategory == 'All' && cat == 'All Categories') ||
            _selectedCategory.toLowerCase() == cat.toLowerCase();
        return PopupMenuItem<String>(
          value: cat,
          height: 38,
          child: Row(
            children: [
              Icon(
                LucideIcons.tag,
                size: 13,
                color: isItemActive ? const Color(0xFF16A34A) : const Color(0xFF9CA3AF),
              ),
              const SizedBox(width: 8),
              Text(
                cat,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: isItemActive ? FontWeight.w700 : FontWeight.w500,
                  color: isItemActive ? const Color(0xFF166534) : const Color(0xFF1F2937),
                ),
              ),
              if (isItemActive) ...[
                const Spacer(),
                const Icon(LucideIcons.check, size: 14, color: Color(0xFF16A34A)),
              ],
            ],
          ),
        );
      }).toList(),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF16A34A) : const Color(0xFFE5E7EB),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.tag,
              size: 14,
              color: isSelected ? const Color(0xFF16A34A) : const Color(0xFF64748B),
            ),
            const SizedBox(width: 6),
            Text(
              displayLabel,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isSelected ? const Color(0xFF166534) : const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              LucideIcons.chevronDown,
              size: 13,
              color: isSelected ? const Color(0xFF16A34A) : const Color(0xFF64748B),
            ),
          ],
        ),
      ),
    );
  }

  // Filter popup overlay methods
  void _toggleFilterPopup() {
    if (_filterOverlayEntry != null) {
      _closeFilterPopup();
    } else {
      _openFilterPopup();
    }
  }

  void _closeFilterPopup() {
    _filterOverlayEntry?.remove();
    _filterOverlayEntry = null;
  }

  void _openFilterPopup() {
    _closeFilterPopup();

    _filterOverlayEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeFilterPopup,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              width: 350,
              child: CompositedTransformFollower(
                link: _filterLayerLink,
                showWhenUnlinked: false,
                offset: const Offset(0, 46),
                child: Material(
                  elevation: 16,
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  shadowColor: Colors.black.withValues(alpha: 0.15),
                  child: StatefulBuilder(
                    builder: (context, setPopupState) {
                      return _buildFilterPopupContent(setPopupState);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_filterOverlayEntry!);
  }

  // The actual popup menu content matching Screenshot 2
  Widget _buildFilterPopupContent(StateSetter setPopupState) {
    return Container(
      width: 350,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Text(
            'PRODUCT LIST FILTER & SORT',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF64748B),
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 14),

          // Subheader: VIEW PRODUCT LIST IN:
          Text(
            'VIEW PRODUCT LIST IN:',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF94A3B8),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 8),

          // 1. Alphabet Wise (A -> Z)
          _buildPopupOptionCard(
            title: 'Alphabet Wise (A → Z)',
            subtitle: 'Sort products by name A to Z',
            icon: LucideIcons.arrowDownUp,
            isSelected: _sortMode == 'alphabetAZ',
            onTap: () {
              setPopupState(() {
                _sortMode = 'alphabetAZ';
                _selectedLetter = 'All';
              });
              setState(() {
                _sortMode = 'alphabetAZ';
                _selectedLetter = 'All';
              });
              _closeFilterPopup();
            },
          ),

          // 2. Alphabet Wise (Z -> A)
          _buildPopupOptionCard(
            title: 'Alphabet Wise (Z → A)',
            subtitle: 'Sort products by name Z to A',
            icon: LucideIcons.arrowDownUp,
            isSelected: _sortMode == 'alphabetZA',
            onTap: () {
              setPopupState(() {
                _sortMode = 'alphabetZA';
                _selectedLetter = 'All';
              });
              setState(() {
                _sortMode = 'alphabetZA';
                _selectedLetter = 'All';
              });
              _closeFilterPopup();
            },
          ),

          // 3. Code Wise (0 -> 9 / A -> Z)
          _buildPopupOptionCard(
            title: 'Code Wise (0 → 9 / A → Z)',
            subtitle: 'Sort by SKU / Barcode / Code',
            icon: LucideIcons.barcode,
            isSelected: _sortMode == 'codeAsc',
            onTap: () {
              setPopupState(() {
                _sortMode = 'codeAsc';
              });
              setState(() {
                _sortMode = 'codeAsc';
              });
              _closeFilterPopup();
            },
          ),

          // 4. Code Wise (9 -> 0 / Z -> A)
          _buildPopupOptionCard(
            title: 'Code Wise (9 → 0 / Z → A)',
            subtitle: 'Reverse code sequence',
            icon: LucideIcons.barcode,
            isSelected: _sortMode == 'codeDesc',
            onTap: () {
              setPopupState(() {
                _sortMode = 'codeDesc';
              });
              setState(() {
                _sortMode = 'codeDesc';
              });
              _closeFilterPopup();
            },
          ),

          const SizedBox(height: 16),

          // Subheader: SEARCH IN FIELD:
          Text(
            'SEARCH IN FIELD:',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF94A3B8),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 8),

          // 3 Pill buttons: [All Fields], [Name (A-Z)], [Code / SKU]
          Row(
            children: [
              Expanded(
                child: _buildSearchFieldPill(
                  label: 'All Fields',
                  field: 'all',
                  setPopupState: setPopupState,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSearchFieldPill(
                  label: 'Name (A-Z)',
                  field: 'name',
                  setPopupState: setPopupState,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSearchFieldPill(
                  label: 'Code / SKU',
                  field: 'code',
                  setPopupState: setPopupState,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Single option item in popup menu
  Widget _buildPopupOptionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: isSelected ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: isSelected ? const Color(0xFF16A34A) : const Color(0xFF475569),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? const Color(0xFF166534) : const Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  const Icon(LucideIcons.check, size: 14, color: Color(0xFF16A34A)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Pill toggle button in popup menu
  Widget _buildSearchFieldPill({
    required String label,
    required String field,
    required StateSetter setPopupState,
  }) {
    final isSelected = _searchField == field;

    return Material(
      color: isSelected ? const Color(0xFFE8F5E9) : Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: () {
          setPopupState(() {
            _searchField = field;
          });
          setState(() {
            _searchField = field;
          });
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? const Color(0xFF166534) : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  // Alphabet Jump Bar (Matching Screenshot 3)
  Widget _buildAlphabetJumpBar() {
    final letters = [
      'All', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K',
      'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z'
    ];

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Text(
            'JUMP TO:',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF64748B),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: letters.map((letter) {
                  final isSelected = _selectedLetter == letter;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedLetter = letter;
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: letter == 'All' ? 10 : 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF16A34A)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          letter,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? Colors.white : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Active Filter Banner (Matching Screenshot 3 & 4)
  Widget _buildActiveFilterBanner(int count) {
    String badgeText;
    IconData badgeIcon = LucideIcons.slidersHorizontal;

    if (_selectedLetter != 'All') {
      badgeText = 'Alphabet (A-Z) • Starts with: $_selectedLetter';
      badgeIcon = LucideIcons.arrowDownAZ;
    } else if (_sortMode == 'alphabetAZ') {
      badgeText = 'Alphabet (A-Z)';
      badgeIcon = LucideIcons.arrowDownAZ;
    } else if (_sortMode == 'alphabetZA') {
      badgeText = 'Alphabet (Z-A)';
      badgeIcon = LucideIcons.arrowUpZA;
    } else if (_sortMode == 'codeAsc') {
      badgeText = 'Code Wise (0-9 / A-Z)';
      badgeIcon = LucideIcons.barcode;
    } else if (_sortMode == 'codeDesc') {
      badgeText = 'Code Wise (9-0 / Z-A)';
      badgeIcon = LucideIcons.barcode;
    } else if (_searchField == 'code') {
      badgeText = 'Search: Code/SKU Only';
      badgeIcon = LucideIcons.barcode;
    } else if (_searchField == 'name') {
      badgeText = 'Search: Name Only';
      badgeIcon = LucideIcons.arrowDownUp;
    } else if (_selectedCategory != 'All') {
      badgeText = 'Category: $_selectedCategory';
      badgeIcon = LucideIcons.tag;
    } else if (_searchQuery.isNotEmpty) {
      badgeText = 'Search: "$_searchQuery"';
      badgeIcon = LucideIcons.search;
    } else {
      badgeText = 'Active Filter';
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(
        children: [
          Text(
            'Active Filter:',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF166534),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF86EFAC)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(badgeIcon, size: 12, color: const Color(0xFF16A34A)),
                const SizedBox(width: 5),
                Text(
                  badgeText,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF166534),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '($count items found)',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF15803D),
            ),
          ),
          const Spacer(),
          InkWell(
            onTap: () {
              setState(() {
                _sortMode = 'none';
                _searchField = 'all';
                _selectedLetter = 'All';
                _selectedCategory = 'All';
                _searchQuery = '';
                _searchController.clear();
              });
              _closeFilterPopup();
            },
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                'Reset All',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF16A34A),
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Pill-shaped Curvy Warehouse Dropdown (placed near left of search icon)
  Widget _buildWarehouseDropdown() {
    final warehouses = _posState.warehouses;
    final selectedId = _posState.selectedWarehouseId;
    final selectedLabel = selectedId.isEmpty
        ? 'Warehouse'
        : warehouses
                .where((w) => w.id == selectedId)
                .map((w) => w.name)
                .firstOrNull ??
            _selectedWarehouse;

    return PopupMenuButton<String>(
      onSelected: (val) {
        final label = val.isEmpty
            ? 'Warehouse'
            : warehouses
                    .where((w) => w.id == val)
                    .map((w) => w.name)
                    .firstOrNull ??
                'Warehouse';
        setState(() {
          _selectedWarehouse = label;
        });
        ref.read(posStateProvider.notifier).selectWarehouse(val);
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) => [
        const PopupMenuItem(value: '', child: Text('All Warehouses')),
        ...warehouses.map(
          (w) => PopupMenuItem(value: w.id, child: Text(w.name)),
        ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE5E7EB), width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.warehouse, size: 14, color: Color(0xFF166534)),
            const SizedBox(width: 6),
            Text(
              selectedLabel,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
            const SizedBox(width: 4),
            const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 3. PRODUCT CATALOG GRID (Modern Curvy Cards)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildProductCatalogGrid(double availableWidth) {
    final pos = _posState;
    if (pos.isLoadingCatalog && _products.isEmpty) {
      return Container(
        height: 240,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF059669)),
            SizedBox(height: 12),
            Text(
              'Loading POS catalog...',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF4B5563)),
            ),
          ],
        ),
      );
    }

    if (pos.catalogError != null && _products.isEmpty) {
      return Container(
        height: 220,
        padding: const EdgeInsets.all(20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(LucideIcons.circleAlert, size: 32, color: Color(0xFFDC2626)),
            const SizedBox(height: 8),
            Text(
              pos.catalogError!,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF991B1B)),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => ref.read(posStateProvider.notifier).refreshAll(),
              icon: const Icon(LucideIcons.refreshCw, size: 13),
              label: const Text('Retry', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                elevation: 0,
              ),
            ),
          ],
        ),
      );
    }

    final filtered = _filteredProducts;

    if (filtered.isEmpty) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(LucideIcons.box, size: 36, color: Color(0xFF9CA3AF)),
            const SizedBox(height: 10),
            Text(
              _products.isEmpty ? 'No products available in this account' : 'No matching products found',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF4B5563)),
            ),
          ],
        ),
      );
    }

    int crossAxisCount = 4;
    if (availableWidth < 700) {
      crossAxisCount = 2;
    } else if (availableWidth < 1000) {
      crossAxisCount = 3;
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: filtered.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: _posSettings.showInternalPosPictures ? 0.72 : 1.22,
      ),
      itemBuilder: (context, index) {
        final product = filtered[index];
        final cartQty = _getCartQuantity(product.id);
        final isInCart = cartQty > 0;

        return InkWell(
          onTap: () => _addToCart(product),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isInCart ? const Color(0xFF2563EB) : const Color(0xFFE5E7EB),
                width: isInCart ? 1.6 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: isInCart
                      ? const Color(0xFF2563EB).withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top Row: Category tag + (i) info + In Cart pill / 3-Dots Action Popup
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          product.category.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF475569),
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isInCart)
                          Container(
                            margin: const EdgeInsets.only(right: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEA580C),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$cartQty In Cart',
                              style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                          ),
                        InkWell(
                          onTap: () => _showProductInfoDialog(product),
                          borderRadius: BorderRadius.circular(10),
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(LucideIcons.info, size: 13, color: Color(0xFF64748B)),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Theme(
                      data: Theme.of(context).copyWith(cardColor: Colors.white),
                      child: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 160),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFFE5E7EB)),
                        ),
                        elevation: 8,
                        color: Colors.white,
                        icon: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                          ),
                          child: const Icon(LucideIcons.ellipsisVertical, size: 13, color: Color(0xFF6B7280)),
                        ),
                        onSelected: (val) {
                          if (val == 'edit') {
                            _showEditProductDialog(product);
                          } else if (val == 'increase') {
                            _showIncreaseStockDialog(product);
                          } else if (val == 'decrease') {
                            _showDecreaseStockDialog(product);
                          } else if (val == 'delete') {
                            _deleteProduct(product);
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            height: 38,
                            child: Row(
                              children: [
                                const Icon(LucideIcons.penSquare, size: 15, color: Color(0xFF2563EB)),
                                const SizedBox(width: 10),
                                Text('Edit Item', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF1F2937))),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'increase',
                            height: 38,
                            child: Row(
                              children: [
                                const Icon(LucideIcons.trendingUp, size: 15, color: Color(0xFF16A34A)),
                                const SizedBox(width: 10),
                                Text('Increase Stock', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF1F2937))),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'decrease',
                            height: 38,
                            child: Row(
                              children: [
                                const Icon(LucideIcons.trendingDown, size: 15, color: Color(0xFFEA580C)),
                                const SizedBox(width: 10),
                                Text('Decrease Stock', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF1F2937))),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(height: 1),
                          PopupMenuItem(
                            value: 'delete',
                            height: 38,
                            child: Row(
                              children: [
                                const Icon(LucideIcons.trash2, size: 15, color: Color(0xFFEF4444)),
                                const SizedBox(width: 10),
                                Text('Delete Item', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFFEF4444))),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                  ],
                ),

                if (_posSettings.showInternalPosPictures) ...[
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: (product.imageUrl != null &&
                              product.imageUrl!.trim().isNotEmpty)
                          ? Image.network(
                              product.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  _buildProductImagePlaceholder(product.category),
                            )
                          : _buildProductImagePlaceholder(product.category),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // Product Name + SKU
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF111827),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            product.sku,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF9CA3AF)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Bottom Row: Price + Dynamic Stock Pill (Reduces dynamically with cart additions)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: RichText(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                        children: [
                          TextSpan(
                            text: '₹${_formatIndianCurrency(product.price)} ',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: const Color(0xFF111827),
                            ),
                          ),
                          TextSpan(
                            text: '/ ${product.unit}',
                            style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF6B7280)),
                          ),
                        ],
                      ),
                    ),
                    ),
                    const SizedBox(width: 4),
                    // Dynamic Stock badge: Automatically reflects stock minus cart quantity
                    Builder(
                      builder: (context) {
                        final availableStock = _getAvailableStock(product);

                        if (availableStock == 0) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'OUT',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFEF4444),
                              ),
                            ),
                          );
                        } else if (availableStock < 10) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$availableStock PCS\nleft',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFD97706),
                                height: 1.0,
                              ),
                            ),
                          );
                        } else {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$availableStock PCS\nleft',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF16A34A),
                                height: 1.0,
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProductImagePlaceholder(String category) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(LucideIcons.box, size: 28, color: Color(0xFF94A3B8)),
        const SizedBox(height: 6),
        Text(
          category.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF94A3B8),
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 4. RIGHT CHECKOUT & CART PANEL
  // ═══════════════════════════════════════════════════════════════
  Widget _buildRightCheckoutPanel({bool isFixedBottom = true}) {
    final custQuery = _customerSearchCtrl.text.trim().toLowerCase();
    final filteredCustomers = _customers.where((c) {
      if (custQuery.isEmpty) return true;
      return c.name.toLowerCase().contains(custQuery) ||
          c.phone.toLowerCase().contains(custQuery) ||
          c.custCode.toLowerCase().contains(custQuery);
    }).toList();

    final topSection = Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Customer Search + List (N) + Add + Barcode Scanner (Images 1 & 4)
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.user, size: 14, color: Color(0xFF94A3B8)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _customerSearchCtrl,
                          onTap: () => setState(() => _showCustomerDropdown = true),
                          onChanged: (_) => setState(() => _showCustomerDropdown = true),
                          style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
                          decoration: InputDecoration(
                            hintText: _selectedCustomer != null
                                ? _selectedCustomer!.name
                                : 'Search customer (name, phone...',
                            hintStyle: TextStyle(
                              fontSize: 11.5,
                              color: _selectedCustomer != null
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFF94A3B8),
                              fontWeight: _selectedCustomer != null
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (_selectedCustomer != null)
                        InkWell(
                          onTap: () {
                            ref.read(posStateProvider.notifier).selectCustomer(null);
                            setState(() {
                              _customerSearchCtrl.clear();
                            });
                          },
                          child: const Padding(
                            padding: EdgeInsets.only(right: 4),
                            child: Icon(LucideIcons.x, size: 13, color: Color(0xFF94A3B8)),
                          ),
                        ),
                      InkWell(
                        onTap: () => setState(() => _showCustomerDropdown = !_showCustomerDropdown),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'List (${_customers.length})',
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                _showCustomerDropdown ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                                size: 11,
                                color: const Color(0xFF475569),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: _openAddCustomerDialog,
                icon: const Icon(LucideIcons.userPlus, size: 13, color: Color(0xFF059669)),
                label: const Text('Add', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFA7F3D0)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  minimumSize: const Size(0, 38),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Open Camera / Barcode Scanner',
                child: InkWell(
                  onTap: _openBarcodeScannerDialog,
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: const Icon(LucideIcons.scanBarcode, size: 17, color: Color(0xFF059669)),
                  ),
                ),
              ),
            ],
          ),

          // Registered Customers Dropdown Card (Image 4)
          if (_showCustomerDropdown) ...[
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Registered Customers (${filteredCustomers.length})',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                        ),
                        InkWell(
                          onTap: () => setState(() => _showCustomerDropdown = false),
                          child: const Text('Close', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: filteredCustomers.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      itemBuilder: (_, idx) {
                        final c = filteredCustomers[idx];
                        return InkWell(
                          onTap: () {
                            final model = _posState.customers
                                .where((m) => m.id == c.id || m.phone == c.phone)
                                .firstOrNull;
                            ref.read(posStateProvider.notifier).selectCustomer(model);
                            setState(() {
                              _showCustomerDropdown = false;
                              _customerSearchCtrl.clear();
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(c.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(4)),
                                            child: Text(c.custCode, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Phone: ${c.phone.isNotEmpty ? c.phone : '—'}  Email: ${c.email.isNotEmpty ? c.email : '—'}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(6)),
                                  child: Text('${c.points} pts', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFD97706))),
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
            ),
          ],

          const SizedBox(height: 12),

          // ─── B. CART HEADER ───
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'CART${_cart.isNotEmpty ? ' (${_cart.length})' : ''}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF475569),
                      letterSpacing: 0.4,
                    ),
                  ),
                  if (_posState.activeHeldCartLabel != null &&
                      _posState.activeHeldCartLabel!.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: Color(0xFF16A34A),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _posState.activeHeldCartLabel!,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF166534),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: () {
                      ref.read(posStateProvider.notifier).startNewEmptyCart();
                      _discountCtrl.clear();
                      setState(() => _showHeldCartsDropdown = false);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Text(
                        '+ New Cart',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: _toggleHoldCart,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _posState.activeHeldCartId != null
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _posState.activeHeldCartId != null
                              ? const Color(0xFF86EFAC)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        _posState.activeHeldCartId != null ? 'Held (Update)' : 'Hold Cart',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _posState.activeHeldCartId != null
                              ? const Color(0xFF166534)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                  if (_hasHeldCart)
                    InkWell(
                      onTap: () => setState(() => _showHeldCartsDropdown = !_showHeldCartsDropdown),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.shoppingCart, size: 11, color: Color(0xFFD97706)),
                            const SizedBox(width: 4),
                            Text(
                              'Carts (${_posState.heldCarts.length})',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB45309),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              _showHeldCartsDropdown ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                              size: 11,
                              color: const Color(0xFFB45309),
                            ),
                          ],
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: () {
                      _clearCart();
                      setState(() => _showHeldCartsDropdown = false);
                    },
                    child: const Text(
                      'Clear Cart',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFEF4444)),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 6),
        ],
      ),
    );

    final Widget? heldCartsPopover = (_showHeldCartsDropdown && _hasHeldCart)
        ? Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Held Carts (${_posState.heldCarts.length})',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const Text(
                              'Select a cart to resume editing',
                              style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _showHeldCartsDropdown = false),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(LucideIcons.x, size: 14, color: Color(0xFF64748B)),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _posState.heldCarts.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (_, idx) {
                      final held = _posState.heldCarts[idx];
                      final isActive = _posState.activeHeldCartId == held.id;
                      return InkWell(
                        onTap: () async {
                          await ref.read(posStateProvider.notifier).restoreHeldCart(held);
                          if (mounted) {
                            setState(() => _showHeldCartsDropdown = false);
                          }
                        },
                        child: Container(
                          color: isActive ? const Color(0xFFECFDF5) : Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (isActive) ...[
                                          Container(
                                            width: 6,
                                            height: 6,
                                            margin: const EdgeInsets.only(right: 5),
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF16A34A),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                        Flexible(
                                          child: Text(
                                            held.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: isActive ? const Color(0xFF166534) : const Color(0xFF0F172A),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${held.totalQty} items • ₹${_formatIndianCurrency(held.estimatedTotal)}',
                                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(LucideIcons.penLine, size: 13, color: Color(0xFF64748B)),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                onPressed: () => _showRenameHeldCartDialog(held),
                              ),
                              IconButton(
                                icon: const Icon(LucideIcons.trash2, size: 13, color: Color(0xFFEF4444)),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    await ref.read(posStateProvider.notifier).deleteHeldCart(held.id);
                                  } catch (e) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Failed to delete held cart: $e'),
                                        backgroundColor: const Color(0xFFDC2626),
                                        behavior: SnackBarBehavior.floating,
                                        width: 360,
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                InkWell(
                  onTap: () {
                    ref.read(posStateProvider.notifier).startNewEmptyCart();
                    _discountCtrl.clear();
                    setState(() => _showHeldCartsDropdown = false);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    child: const Text(
                      '+ Start New Empty Cart',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        : null;

    final cartListWidget = _cart.isEmpty
        ? Container(
            padding: const EdgeInsets.symmetric(vertical: 36),
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.receiptText, size: 22, color: Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Cart is Empty',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Select products from catalog to\nbegin billing.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                ),
              ],
            ),
          )
        : ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            shrinkWrap: !isFixedBottom,
            itemCount: _cart.length,
            separatorBuilder: (_, _) => const Divider(height: 14, color: Color(0xFFF3F4F6)),
            itemBuilder: (context, index) {
              final line = _cart[index];

              return Row(
                children: [
                  // Name & Unit Price
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.product.name,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111827),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '₹${_formatIndianCurrency(line.product.price)} / ${line.product.unit}',
                          style: const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280)),
                        ),
                      ],
                    ),
                  ),

                  // Stepper: [-] X PCS [+]
                  Container(
                    height: 26,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => _decrementCartItem(index),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(LucideIcons.minus, size: 11, color: Color(0xFF374151)),
                          ),
                        ),
                        Text(
                          '${line.quantity}  ${line.product.unit}',
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                        ),
                        InkWell(
                          onTap: () => _incrementCartItem(index),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(LucideIcons.plus, size: 11, color: Color(0xFF374151)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Line Total
                  Text(
                    '₹${_formatIndianCurrency(line.total)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF111827),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Trash button
                  InkWell(
                    onTap: () => _removeCartItem(index),
                    child: const Icon(LucideIcons.trash2, size: 13, color: Color(0xFFEF4444)),
                  ),
                ],
              );
            },
          );

    final allocatedPts = _posState.allocatedPointsPreview;

    final bottomPaymentSection = Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _paymentSummaryExpanded = !_paymentSummaryExpanded),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'PAYMENT SUMMARY',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569), letterSpacing: 0.4),
                ),
                Icon(
                  _paymentSummaryExpanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 15,
                  color: const Color(0xFF64748B),
                ),
              ],
            ),
          ),

          if (_paymentSummaryExpanded) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: Discount Box + Points Allocation
                Expanded(
                  flex: 11,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'DISCOUNT (${_isDiscountPercent ? '%' : '₹'})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  onTap: () => ref
                                      .read(posStateProvider.notifier)
                                      .setDiscount(isPercent: true, value: _discountValue),
                                  child: Text(
                                    '%',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: _isDiscountPercent ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                                const Text(' | ', style: TextStyle(fontSize: 8.5, color: Color(0xFFCBD5E1))),
                                InkWell(
                                  onTap: () => ref
                                      .read(posStateProvider.notifier)
                                      .setDiscount(isPercent: false, value: _discountValue),
                                  child: Text(
                                    'Flat',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: !_isDiscountPercent ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: TextField(
                                controller: _discountCtrl,
                                enabled: _cart.isNotEmpty,
                                keyboardType: TextInputType.number,
                                onChanged: (v) => ref.read(posStateProvider.notifier).setDiscount(
                                      isPercent: _isDiscountPercent,
                                      value: double.tryParse(v.trim()) ?? 0,
                                    ),
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                                decoration: InputDecoration(
                                  hintText: _cart.isEmpty ? 'Cart is empty' : '0',
                                  hintStyle: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 5),
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _isDiscountPercent ? 'Max: 100%' : 'Max: ₹${_formatIndianCurrency(_subtotal)}',
                              style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(LucideIcons.award, size: 11, color: Color(0xFF059669)),
                                    SizedBox(width: 4),
                                    Text('POINTS ALLOCATION', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                                  ],
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: _selectedCustomer != null ? Colors.transparent : const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      _selectedCustomer != null ? _selectedCustomer!.name : 'Walk-in (Not Allocated)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.bold,
                                        color: _selectedCustomer != null ? const Color(0xFF166534) : const Color(0xFFD97706),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Expanded(child: _miniPts('AVAILABLE', '${_selectedCustomer?.points ?? 0} pts')),
                                Expanded(child: _miniPts('REDEEMED', '${_ptsRedeemed.toInt()} pts')),
                                Expanded(child: _miniPts('ALLOCATED', '+$allocatedPts pts', isGreen: true)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            if (_selectedCustomer == null)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      '+$allocatedPts pts available on this bill',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () => setState(() => _showCustomerDropdown = true),
                                    child: const Text(
                                      'Select customer',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 26,
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFFA7F3D0)),
                                      ),
                                      child: TextField(
                                        controller: _redeemPtsCtrl,
                                        keyboardType: TextInputType.number,
                                        onChanged: (v) {
                                          final pts = int.tryParse(v.trim()) ?? 0;
                                          ref.read(posStateProvider.notifier).setLoyaltyPointsRedeemed(pts);
                                        },
                                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                                        decoration: InputDecoration(
                                          hintText: 'Redeem (Max ${_posState.maxRedeemablePoints} pts)',
                                          hintStyle: const TextStyle(fontSize: 9.5, color: Color(0xFF94A3B8)),
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(vertical: 5),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: _posState.maxRedeemablePoints > 0
                                        ? () {
                                            final maxPts = _posState.maxRedeemablePoints;
                                            _redeemPtsCtrl.text = '$maxPts';
                                            ref.read(posStateProvider.notifier).setLoyaltyPointsRedeemed(maxPts);
                                          }
                                        : null,
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      height: 26,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: _posState.maxRedeemablePoints > 0
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFFCBD5E1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'Max',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                // Right: Subtotal, GST Edit, Round Off, PAYABLE
                Expanded(
                  flex: 9,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Subtotal', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '₹${_formatIndianCurrency(_subtotal)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Text('Total GST', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '₹${_gstAmount.toStringAsFixed(2)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: _showEditGstDialog,
                            child: const Text('Edit', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Round Off', style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8))),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${_roundOff >= 0 ? '+' : ''}₹${_roundOff.toStringAsFixed(2)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 16, color: Color(0xFFE2E8F0)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          const Text('PAYABLE', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                          const SizedBox(width: 6),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                '₹${_formatIndianCurrency(_payableAmount)}',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A), letterSpacing: -0.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_selectedCustomer != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('CREDIT HELD', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                    Text(
                      '₹${formatPosInr(_selectedCustomer!.creditHeld)} (Limit: ₹${formatPosInr(_selectedCustomer!.creditLimit)})',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                  ],
                ),
              ),
            ],
          ],

          const SizedBox(height: 10),

          // 4 Payment Buttons: Cash, UPI, Card, Credit (Images 1 & 4)
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _posState.isCheckingOut ? null : () => _showCheckoutSuccess('Cash'),
                  icon: const Icon(LucideIcons.dollarSign, size: 13),
                  label: const Text('Cash', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _posState.isCheckingOut ? null : () => _showCheckoutSuccess('UPI'),
                  icon: const Icon(LucideIcons.smartphone, size: 13),
                  label: const Text('UPI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _posState.isCheckingOut ? null : () => _showCheckoutSuccess('Card'),
                  icon: const Icon(LucideIcons.creditCard, size: 13),
                  label: const Text('Card', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              if (_posSettings.allowCreditSales) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _posState.isCheckingOut ? null : () => _showCheckoutSuccess('Credit'),
                    icon: const Icon(LucideIcons.receiptText, size: 13),
                    label: const Text('Credit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEA580C),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    final cartArea = Stack(
      clipBehavior: Clip.none,
      children: [
        cartListWidget,
        if (heldCartsPopover != null)
          Positioned(
            top: 2,
            right: 14,
            width: 288,
            child: heldCartsPopover,
          ),
      ],
    );

    if (isFixedBottom) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          topSection,
          Expanded(child: cartArea),
          bottomPaymentSection,
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          topSection,
          cartArea,
          bottomPaymentSection,
        ],
      );
    }
  }

  Widget _miniPts(String label, String val, {bool isGreen = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 7.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
        ),
        Text(
          val,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: isGreen ? const Color(0xFF059669) : const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}

