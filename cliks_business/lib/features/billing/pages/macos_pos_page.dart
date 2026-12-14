import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/pos_barcode_scanner_dialog.dart';
import '../widgets/pos_modals.dart';
import '../widgets/pos_settings_dialog.dart';
import '../widgets/quick_register_item_dialog.dart';
import '../../customer_view/pages/customer_home_page.dart';

class _PosProductItem {
  final String id;
  String name;
  String sku;
  String category;
  double price;
  int stock;
  String? imageUrl;
  final String unit = 'PCS';

  _PosProductItem({
    required this.id,
    required this.name,
    required this.sku,
    required this.category,
    required this.price,
    required this.stock,
  });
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
  PosRegisteredCustomer? _selectedCustomer;
  final List<PosRegisteredCustomer> _customers = [
    const PosRegisteredCustomer(
      id: 'c1',
      custCode: 'CUST-6299',
      name: 'sdkhjcb',
      phone: '9283923847',
      email: 'kdhjfsb123@bnxmail.com',
      points: 0,
    ),
    const PosRegisteredCustomer(
      id: 'c2',
      custCode: 'CUST-1136',
      name: 'ramani',
      phone: '9952542226',
      email: 'ramaniteam123@bnxmail.com',
      points: 0,
    ),
    const PosRegisteredCustomer(
      id: 'c3',
      custCode: 'CUST-9807',
      name: 'NIIT400',
      phone: '9456161498',
      email: 'aruntest@bnxmail.com',
      points: 0,
    ),
  ];

  // Payment modifiers
  bool _isDiscountPercent = true;
  double _discountValue = 0.0;
  final TextEditingController _discountCtrl = TextEditingController();
  double _gstRate = 0.18; // 18%
  final double _ptsRedeemed = 0.0;
  bool _paymentSummaryExpanded = true;

  // Held cart & Order history
  List<_PosCartLine>? _heldCart;
  late List<PosOrderRecord> _orderHistory;
  PosSystemSettings _posSettings = const PosSystemSettings();

  // Product Catalog matching screenshot
  late List<_PosProductItem> _products;

  // Active Cart
  late List<_PosCartLine> _cart;

  @override
  void initState() {
    super.initState();

    _products = [
      _PosProductItem(
        id: '1',
        name: 'a new digit product',
        sku: 'SKU: SKU-3752',
        category: 'General',
        price: 10004399.00,
        stock: 416,
      ),
      _PosProductItem(
        id: '2',
        name: 'apple',
        sku: 'SKU: app',
        category: 'Electronics',
        price: 500.00,
        stock: 8,
      ),
      _PosProductItem(
        id: '3',
        name: 'BMW car',
        sku: 'SKU: BMW-788',
        category: 'vehicles',
        price: 80000.00,
        stock: 35,
      ),
      _PosProductItem(
        id: '4',
        name: 'car',
        sku: 'SKU: 54',
        category: 'Electronics',
        price: 545.00,
        stock: 29,
      ),
      _PosProductItem(
        id: '5',
        name: 'carrot',
        sku: 'SKU: SKU-746095',
        category: 'General',
        price: 526.00,
        stock: 1180,
      ),
      _PosProductItem(
        id: '6',
        name: 'erferfa',
        sku: 'SKU: n rcn',
        category: 'General',
        price: 0.00,
        stock: 0,
      ),
      _PosProductItem(
        id: '7',
        name: 'esrdfg',
        sku: 'SKU: rvs',
        category: 'Electronics',
        price: 5465.00,
        stock: 47,
      ),
      _PosProductItem(
        id: '8',
        name: 'laptop',
        sku: 'SKU: j- rcn',
        category: 'Electronics',
        price: 54000.00,
        stock: 72,
      ),
      _PosProductItem(
        id: '9',
        name: 'macbook',
        sku: 'SKU: MAC-02',
        category: 'Electronics',
        price: 124999.00,
        stock: 15,
      ),
      _PosProductItem(
        id: '10',
        name: 'milk',
        sku: 'SKU: MILK-101',
        category: 'General',
        price: 65.00,
        stock: 140,
      ),
      _PosProductItem(
        id: '11',
        name: 'new bottle',
        sku: 'SKU: BOT-99',
        category: 'Electronics',
        price: 799.00,
        stock: 55,
      ),
      _PosProductItem(
        id: '12',
        name: 'new product',
        sku: 'SKU: FW-11',
        category: 'Footwear',
        price: 1899.00,
        stock: 20,
      ),
      _PosProductItem(
        id: '13',
        name: 'curd aarokya',
        sku: 'SKU: wijdhedh',
        category: 'Electronics',
        price: 45.00,
        stock: 45,
      ),
      _PosProductItem(
        id: '14',
        name: 'gulob jamun',
        sku: 'SKU: GUL-01',
        category: 'Food',
        price: 120.00,
        stock: 50,
      ),
      _PosProductItem(
        id: '15',
        name: 'orange juice',
        sku: 'SKU: BEV-03',
        category: 'Food',
        price: 90.00,
        stock: 30,
      ),
      _PosProductItem(
        id: '16',
        name: 'pizza',
        sku: 'SKU: PIZ-01',
        category: 'Food',
        price: 299.00,
        stock: 25,
      ),
      _PosProductItem(
        id: '17',
        name: 'redmi note',
        sku: 'SKU: MOB-88',
        category: 'Electronics',
        price: 14999.00,
        stock: 40,
      ),
      _PosProductItem(
        id: '18',
        name: 'samsung s24',
        sku: 'SKU: SAM-24',
        category: 'Electronics',
        price: 79999.00,
        stock: 18,
      ),
      _PosProductItem(
        id: '19',
        name: 'tomato',
        sku: 'SKU: VEG-02',
        category: 'General',
        price: 40.00,
        stock: 200,
      ),
      _PosProductItem(
        id: '20',
        name: 'usb cable',
        sku: 'SKU: ACC-10',
        category: 'Electronics',
        price: 199.00,
        stock: 95,
      ),
      _PosProductItem(
        id: '21',
        name: 'vanilla ice cream',
        sku: 'SKU: DES-05',
        category: 'Food',
        price: 80.00,
        stock: 60,
      ),
      _PosProductItem(
        id: '22',
        name: 'wireless mouse',
        sku: 'SKU: ACC-55',
        category: 'Electronics',
        price: 699.00,
        stock: 42,
      ),
    ];

    // Initial Cart items (starts empty matching screenshot)
    _cart = [];
    _orderHistory = [
      PosOrderRecord(
        billNo: 'MS--000002',
        createdAt: DateTime.now(),
        customerName: 'ramani',
        billedBy: 'ravinew2004',
        paymentMode: 'CASH',
        subtotal: 4208,
        gstAmount: 757.43,
        roundOff: -0.43,
        totalAmount: 4965,
        items: const [
          PosOrderLine(name: 'carrot', qty: 8, unit: 'PCS', price: 526, hsn: '547'),
        ],
      ),
    ];
  }

  @override
  void dispose() {
    _closeFilterPopup();
    _searchController.dispose();
    _customerSearchCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  int _getCartQuantity(String productId) {
    for (final item in _cart) {
      if (item.product.id == productId) {
        return item.quantity;
      }
    }
    return 0;
  }

  int _getAvailableStock(_PosProductItem product) {
    final inCart = _getCartQuantity(product.id);
    final available = product.stock - inCart;
    return available < 0 ? 0 : available;
  }

  void _addToCart(_PosProductItem product) {
    final available = _getAvailableStock(product);
    if (available <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product.name} is out of available stock!', style: GoogleFonts.inter()),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
      return;
    }

    setState(() {
      final index = _cart.indexWhere((line) => line.product.id == product.id);
      if (index >= 0) {
        _cart[index].quantity++;
      } else {
        _cart.add(_PosCartLine(product: product, quantity: 1));
      }
    });
  }

  void _incrementCartItem(int index) {
    final line = _cart[index];
    if (line.quantity >= line.product.stock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cannot add more. Only ${line.product.stock} ${line.product.unit} available in stock!',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          width: 380,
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
    });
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
                      onPressed: () {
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
                        setState(() {
                          product.stock += addQty;
                        });
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Added $addQty PCS to "${product.name}". Total stock is now ${product.stock} PCS.',
                              style: GoogleFonts.inter(),
                            ),
                            backgroundColor: const Color(0xFF16A34A),
                            duration: const Duration(milliseconds: 1800),
                            behavior: SnackBarBehavior.floating,
                            width: 400,
                          ),
                        );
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
                      onPressed: () {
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
                              content: Text('Cannot deduct $deductQty PCS. Current stock is only ${product.stock} PCS.', style: GoogleFonts.inter()),
                              backgroundColor: const Color(0xFFDC2626),
                              behavior: SnackBarBehavior.floating,
                              width: 380,
                            ),
                          );
                          return;
                        }
                        setState(() {
                          product.stock -= deductQty;
                        });
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Deducted $deductQty PCS from "${product.name}". Total stock is now ${product.stock} PCS.', style: GoogleFonts.inter()),
                            backgroundColor: const Color(0xFFEA580C),
                            duration: const Duration(milliseconds: 1800),
                            behavior: SnackBarBehavior.floating,
                            width: 400,
                          ),
                        );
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
    setState(() {
      _products.removeWhere((p) => p.id == product.id);
      _cart.removeWhere((line) => line.product.id == product.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Item "${product.name}" deleted from catalog'),
        duration: const Duration(milliseconds: 1500),
        behavior: SnackBarBehavior.floating,
        width: 380,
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
                      onPressed: () {
                        setState(() {
                          product.name = nameCtrl.text.trim();
                          product.price = double.tryParse(priceCtrl.text.trim()) ?? product.price;
                          product.stock = int.tryParse(stockCtrl.text.trim()) ?? product.stock;
                        });
                        Navigator.of(ctx).pop();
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

  double get _subtotal => _cart.fold(0.0, (sum, line) => sum + line.total);
  double get _discountAmount {
    if (_cart.isEmpty || _discountValue <= 0) return 0.0;
    if (_isDiscountPercent) {
      final pct = _discountValue.clamp(0.0, 100.0);
      return _subtotal * (pct / 100);
    }
    return _discountValue.clamp(0.0, _subtotal);
  }
  double get _taxableAmount => (_subtotal - _discountAmount).clamp(0.0, double.infinity);
  double get _gstAmount => _taxableAmount * _gstRate;
  double get _rawTotal => (_taxableAmount + _gstAmount - _ptsRedeemed).clamp(0.0, double.infinity);
  double get _roundOff => (_rawTotal.roundToDouble() - _rawTotal);
  double get _payableAmount => _rawTotal.roundToDouble();

  int get _todayOrdersCount {
    final now = DateTime.now();
    return _orderHistory
        .where((o) =>
            o.createdAt.year == now.year &&
            o.createdAt.month == now.month &&
            o.createdAt.day == now.day)
        .length;
  }

  double get _todaySalesTotal {
    final now = DateTime.now();
    return _orderHistory
        .where((o) =>
            o.createdAt.year == now.year &&
            o.createdAt.month == now.month &&
            o.createdAt.day == now.day)
        .fold<double>(0.0, (sum, o) => sum + o.totalAmount);
  }

  void _openPosSettingsDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => PosSystemSettingsDialog(
        initialSettings: _posSettings,
        onSave: (updated) {
          setState(() => _posSettings = updated);
          ScaffoldMessenger.of(context).showSnackBar(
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

  void _handleBarcodeScanned(String code) {
    final q = code.trim().toLowerCase();
    if (q.isEmpty) return;

    final match = _products.where((p) {
      final rawSku = p.sku.replaceFirst(RegExp(r'^SKU:\s*', caseSensitive: false), '').trim().toLowerCase();
      return rawSku == q ||
          p.sku.toLowerCase() == q ||
          p.id.toLowerCase() == q ||
          p.name.toLowerCase() == q ||
          rawSku.contains(q);
    }).firstOrNull;

    if (match != null) {
      _addToCart(match);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Scanned "${match.name}" — added to cart.'),
          backgroundColor: const Color(0xFF059669),
          behavior: SnackBarBehavior.floating,
          width: 340,
        ),
      );
    } else {
      setState(() {
        _searchQuery = code.trim();
        _searchController.text = code.trim();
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
          setState(() {
            _selectedCustomer = c;
            _showCustomerDropdown = false;
          });
        },
        onRegisterNew: (c) {
          setState(() {
            _customers.insert(0, c);
            _selectedCustomer = c;
            _showCustomerDropdown = false;
          });
        },
      ),
    );
  }

  void _toggleHoldCart() {
    if (_cart.isNotEmpty) {
      setState(() {
        _heldCart = List<_PosCartLine>.from(_cart);
        _cart.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cart placed ON HOLD. Click "Restore Held" to resume.'),
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
    } else if (_heldCart != null && _heldCart!.isNotEmpty) {
      setState(() {
        _cart = List<_PosCartLine>.from(_heldCart!);
        _heldCart = null;
      });
    }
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
                setState(() => _gstRate = pct / 100.0);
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

  void _showCheckoutSuccess(String method) {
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

    final seq = (_orderHistory.length + 1).toString().padLeft(6, '0');
    final order = PosOrderRecord(
      billNo: 'MS--$seq',
      createdAt: DateTime.now(),
      customerName: _selectedCustomer?.name ?? 'Walk-in Customer',
      billedBy: 'Cashier',
      paymentMode: method,
      subtotal: _taxableAmount,
      gstAmount: _gstAmount,
      roundOff: _roundOff,
      totalAmount: _payableAmount,
      items: _cart
          .map((c) => PosOrderLine(
                name: c.product.name,
                qty: c.quantity,
                unit: c.product.unit,
                price: c.product.price,
                gstPercent: _gstRate * 100,
              ))
          .toList(),
    );

    setState(() {
      _orderHistory.insert(0, order);
    });

    _openReceiptDialog(order, clearCartOnNewOrder: true);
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
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (dialogCtx) => PosBarcodeHistoryDialog(
        orders: _orderHistory,
        onShowBill: (order) {
          Navigator.of(dialogCtx).pop();
          _openReceiptDialog(order);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => const QuickRegisterItemDialog(),
              );
            },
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
    final categories = ['All Categories', 'General', 'Electronics', 'vehicles', 'Footwear', 'Food'];
    final displayLabel = _selectedCategory == 'All' ? 'All Categories' : _selectedCategory;
    final bool isSelected = _selectedCategory != 'All';

    return PopupMenuButton<String>(
      onSelected: (val) {
        setState(() {
          _selectedCategory = val == 'All Categories' ? 'All' : val;
        });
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
    return PopupMenuButton<String>(
      onSelected: (val) {
        setState(() {
          _selectedWarehouse = val;
        });
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'Warehouse', child: Text('All Warehouses')),
        const PopupMenuItem(value: 'Main Hub', child: Text('Main Central Hub')),
        const PopupMenuItem(value: 'Retail Store 1', child: Text('Retail Store #1')),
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
              _selectedWarehouse,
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
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.box, size: 36, color: Color(0xFF9CA3AF)),
            SizedBox(height: 10),
            Text(
              'No matching products found',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF4B5563)),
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
                          onTap: () => setState(() {
                            _selectedCustomer = null;
                            _customerSearchCtrl.clear();
                          }),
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
                          onTap: () => setState(() {
                            _selectedCustomer = c;
                            _showCustomerDropdown = false;
                            _customerSearchCtrl.clear();
                          }),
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
          Row(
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
              const Spacer(),
              InkWell(
                onTap: _toggleHoldCart,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _heldCart != null ? const Color(0xFFFEF3C7) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _heldCart != null ? const Color(0xFFFCD34D) : const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    _cart.isEmpty && _heldCart != null ? 'Restore Held' : 'Hold Cart',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _heldCart != null ? const Color(0xFFD97706) : const Color(0xFF475569),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _clearCart,
                child: const Text(
                  'Clear Cart',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFEF4444)),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),
        ],
      ),
    );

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

    final allocatedPts = (_payableAmount / 50).floor();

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
                                  onTap: () => setState(() => _isDiscountPercent = true),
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
                                  onTap: () => setState(() => _isDiscountPercent = false),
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
                                onChanged: (v) => setState(() => _discountValue = double.tryParse(v.trim()) ?? 0),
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
                              children: [
                                const Icon(LucideIcons.award, size: 11, color: Color(0xFF059669)),
                                const SizedBox(width: 4),
                                const Text('POINTS', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: _selectedCustomer != null ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      _selectedCustomer != null ? _selectedCustomer!.name : 'Walk-in',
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
                  onPressed: () => _showCheckoutSuccess('Cash'),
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
                  onPressed: () => _showCheckoutSuccess('UPI'),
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
                  onPressed: () => _showCheckoutSuccess('Card'),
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
                    onPressed: () => _showCheckoutSuccess('Credit'),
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

    if (isFixedBottom) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          topSection,
          Expanded(child: cartListWidget),
          bottomPaymentSection,
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          topSection,
          cartListWidget,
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

