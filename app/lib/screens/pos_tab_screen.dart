import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'pos_checkout_screen.dart';
import 'invoice_voucher_screen.dart';
import '../widgets/product_image_thumb.dart';
import '../widgets/size_stock.dart';

class PosTabScreen extends StatefulWidget {
  final VoidCallback onSaleCompleted;

  const PosTabScreen({super.key, required this.onSaleCompleted});

  @override
  State<PosTabScreen> createState() => _PosTabScreenState();
}

class _PosTabScreenState extends State<PosTabScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final Map<String, int> _cart = {};
  Map<String, int>? _heldCart;
  String _searchQuery = '';
  String _selectedCat = 'সব';
  bool _catExpanded = false;
  bool _stockOnly = false;
  bool _fastSellMode = false;

  static const List<Color> _badgeColors = [
    Color(0xFFE11D48),
    Color(0xFF0057FF),
    Color(0xFF0284C7),
    Color(0xFF4F46E5),
    Color(0xFFD97706),
    Color(0xFF0D9488),
  ];

  int get _totalItemsCount => _cart.values.fold(0, (s, q) => s + q);

  double get _cartSubtotal {
    double sum = 0;
    _cart.forEach((key, qty) {
      final id = key.split('|').first;
      final idx = PartnerFinanceService.products.indexWhere((p) => p.id == id);
      if (idx != -1) {
        sum += PartnerFinanceService.products[idx].sellPrice * qty;
      }
    });
    return sum;
  }

  // Cart key: product id, or 'productId|SIZE' for garments so the
  // same product in different sizes stays on separate cart lines.
  String _cartKey(BusinessProduct p, String? size) =>
      size == null ? p.id : '${p.id}|$size';

  int _cartQtyOf(BusinessProduct p, String size) =>
      _cart[_cartKey(p, size)] ?? 0;

  int _cartQtyTotal(BusinessProduct p) => _cart.entries
      .where((e) => e.key == p.id || e.key.startsWith('${p.id}|'))
      .fold(0, (sum, e) => sum + e.value);

  Future<void> _adjustCart(BusinessProduct p, int delta, {String? size}) async {
    // Garments with size-wise stock: a size must be chosen first.
    if (p.hasSizeStock && size == null) {
      if (delta < 0) {
        final inCart = p.orderedSizes.where((s) => _cartQtyOf(p, s) > 0).toList();
        if (inCart.isEmpty) return;
        if (inCart.length == 1) {
          await _adjustCart(p, delta, size: inCart.first);
          return;
        }
      }
      final picked = await showSizePickerDialog(
        context,
        p,
        cartQtyOf: (s) => _cartQtyOf(p, s),
      );
      if (picked == null || !mounted) return;
      await _adjustCart(p, delta, size: picked);
      return;
    }
    final key = _cartKey(p, size);
    final cur = _cart[key] ?? 0;
    final maxAllowed = size != null
        ? (p.sizeStock[size] ?? 0).floor()
        : p.stock.floor();
    if (cur + delta > maxAllowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(size != null
            ? '${p.name} ($size)-এর স্টক মাত্র ${PartnerFinanceService.toBn(p.sizeStock[size] ?? 0)} ${p.unit}!'
            : '${p.name}-এর স্টক মাত্র ${PartnerFinanceService.toBn(p.stock)} ${p.unit}!')),
      );
      return;
    }
    setState(() {
      final next = (cur + delta).clamp(0, maxAllowed);
      if (next <= 0) {
        _cart.remove(key);
      } else {
        _cart[key] = next;
      }
    });
  }

  void _toggleHoldCart() {
    if (_cart.isNotEmpty) {
      setState(() {
        _heldCart = Map<String, int>.from(_cart);
        _cart.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('বর্তমান কার্ট হোল্ড রাখা হয়েছে!')),
      );
    } else if (_heldCart != null && _heldCart!.isNotEmpty) {
      setState(() {
        _cart.addAll(_heldCart!);
        _heldCart = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('হোল্ড করা কার্ট পুনরায় চালু হয়েছে!')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('হোল্ড করার জন্য আগে পণ্য যোগ করুন')),
      );
    }
  }

  void _openBarcodeModal() {
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('বারকোড স্ক্যান / কোড', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 110,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PartnerTheme.primaryBlue, width: 2),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 40),
                  SizedBox(height: 6),
                  Text('ফ্রেমের ভেতর বারকোড ধরুন', style: TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(
                labelText: 'SKU বা পণ্যের কোড লিখুন (যেমন: OIL-101)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বন্ধ')),
          ElevatedButton(
            onPressed: () {
              final q = codeCtrl.text.trim().toLowerCase();
              final match = PartnerFinanceService.products.where(
                (p) => p.sku.toLowerCase() == q || p.name.toLowerCase().contains(q),
              );
              final target = match.isNotEmpty
                  ? match.first
                  : PartnerFinanceService.products.firstWhere((p) => p.stock > 0, orElse: () => PartnerFinanceService.products.first);
              Navigator.pop(ctx);
              _adjustCart(target, 1);
            },
            child: const Text('কার্টে যোগ'),
          ),
        ],
      ),
    );
  }

  Future<void> _openFullCheckoutPage() async {
    if (_cart.isEmpty) return;
    final res = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => PosCheckoutScreen(cart: _cart)),
    );
    if (!mounted) return;
    setState(() {});
    if (res != null && res['invoice'] is BusinessSaleInvoice) {
      final inv = res['invoice'] as BusinessSaleInvoice;
      final sentSms = res['sendSms'] == true;
      final addr = (res['address'] ?? '').toString();
      setState(() => _cart.clear());
      widget.onSaleCompleted();
      if (sentSms) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('SMS পাঠানোর API এখনো আসেনি (API pending)')),
        );
      }
      _showInvoiceReceipt(inv, customerAddress: addr);
    }
  }

  void _showInvoiceReceipt(BusinessSaleInvoice inv, {String customerAddress = ''}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InvoiceVoucherScreen(
          invoice: inv,
          customerAddress: customerAddress,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);

    final cats = [
      'সব',
      ...{...PartnerFinanceService.categories, ...PartnerFinanceService.products.map((p) => p.category)},
    ];
    final qLow = _searchQuery.toLowerCase();
    final filtered = PartnerFinanceService.products.where((p) {
      final catOk = _selectedCat == 'সব' || p.category == _selectedCat;
      final stockOk = !_stockOnly || p.stock > 0;
      final qOk = _searchQuery.isEmpty ||
          p.name.toLowerCase().contains(qLow) ||
          p.category.toLowerCase().contains(qLow) ||
          p.sku.toLowerCase().contains(qLow);
      return catOk && stockOk && qOk;
    }).toList();

    return Stack(
      children: [
        Column(
          children: [
            // Image 3 Header: বিক্রি + Outlet + 3 Right Icon Buttons (⚡, II, Barcode)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('বিক্রি', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                        Text(PartnerFinanceService.activeOutletName, style: const TextStyle(fontSize: 11, color: Colors.grey), overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  _headerToolBtn(
                    icon: Icons.bolt_rounded,
                    active: _fastSellMode,
                    onTap: () {
                      setState(() => _fastSellMode = !_fastSellMode);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(_fastSellMode ? 'ফাস্ট সেল মোড চালু হয়েছে!' : 'ফাস্ট সেল বন্ধ')),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  _headerToolBtn(
                    icon: Icons.pause_rounded,
                    active: _heldCart != null && _heldCart!.isNotEmpty,
                    onTap: _toggleHoldCart,
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _openBarcodeModal,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryBlue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),

            // Collapsible Category Selector ABOVE Search Bar (click to expand/minimize list)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
              child: Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _catExpanded ? PartnerTheme.primaryBlue : borderCol,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => setState(() => _catExpanded = !_catExpanded),
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        child: Row(
                          children: [
                            const Icon(Icons.category_outlined, size: 16, color: PartnerTheme.primaryBlue),
                            const SizedBox(width: 8),
                            const Text(
                              'ক্যাটাগরি:',
                              style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _selectedCat,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: PartnerTheme.primaryBlue,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${PartnerFinanceService.toBn(filtered.length)}টি',
                              style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              _catExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 20,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ],
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      child: _catExpanded
                          ? ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 220),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Divider(height: 1, color: borderCol),
                                  Flexible(
                                    child: ListView.separated(
                                      shrinkWrap: true,
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      itemCount: cats.length,
                                      separatorBuilder: (_, _) => Divider(height: 1, color: borderCol.withValues(alpha: 0.6)),
                                      itemBuilder: (_, i) {
                                        final c = cats[i];
                                        final sel = c == _selectedCat;
                                        final count = c == 'সব'
                                            ? PartnerFinanceService.products.length
                                            : PartnerFinanceService.products.where((p) => p.category == c).length;
                                        return InkWell(
                                          onTap: () => setState(() {
                                            _selectedCat = c;
                                            _catExpanded = false;
                                          }),
                                          child: Container(
                                            color: sel ? PartnerTheme.primaryBlue.withValues(alpha: 0.08) : null,
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  sel ? Icons.check_circle_rounded : Icons.circle_outlined,
                                                  size: 16,
                                                  color: sel ? PartnerTheme.primaryBlue : Colors.grey,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Text(
                                                    c,
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                                                      color: sel ? PartnerTheme.primaryBlue : null,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  '${PartnerFinanceService.toBn(count)}টি',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: sel ? PartnerTheme.primaryBlue : Colors.grey,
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
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),

            // Image 3 Search Bar + Stock Toggle Pill
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v.trim()),
                      decoration: InputDecoration(
                        hintText: 'পণ্যের নাম, বারকোড বা SKU...',
                        hintStyle: const TextStyle(fontSize: 12),
                        prefixIcon: const Icon(Icons.search, size: 18),
                        filled: true,
                        fillColor: cardBg,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderCol)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderCol)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => setState(() => _stockOnly = !_stockOnly),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: _stockOnly ? PartnerTheme.primaryBlue.withValues(alpha: 0.12) : cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _stockOnly ? PartnerTheme.primaryBlue : borderCol),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.inventory_2_outlined, size: 15, color: _stockOnly ? PartnerTheme.primaryBlue : null),
                          const SizedBox(width: 4),
                          Text('স্টকে আছে', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _stockOnly ? PartnerTheme.primaryBlue : null)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),

            // 3-Column Compact POS Product Grid with Top Photos
            Expanded(
              child: GridView.builder(
                padding: EdgeInsets.fromLTRB(12, 6, 12, _totalItemsCount > 0 ? 94 : 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  mainAxisExtent: 158,
                ),
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final p = filtered[i];
                  final qty = _cartQtyTotal(p);
                  final out = p.stock <= 0;
                  final badgeCol = _badgeColors[i % _badgeColors.length];
                  final imgPath = (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                      ? p.imageAsset!
                      : PartnerFinanceService.defaultImageForProduct(p.name, p.category);

                  return Opacity(
                    opacity: out ? 0.5 : 1.0,
                    child: InkWell(
                      onTap: out
                          ? () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('এই পণ্যটি স্টকে নেই!')))
                          : () => _adjustCart(p, 1),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: qty > 0 ? PartnerTheme.primaryBlue : borderCol,
                            width: qty > 0 ? 1.8 : 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Product Photo Box + Overlapping Stock & Cart Count Badges
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  height: 62,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF6F9FC),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: ProductImageThumb(
                                    imagePath: imgPath,
                                    fit: BoxFit.contain,
                                    fallback: Center(
                                      child: Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(color: badgeCol, borderRadius: BorderRadius.circular(8)),
                                        alignment: Alignment.center,
                                        child: Text(
                                          p.name.isNotEmpty ? p.name[0] : 'P',
                                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: out ? PartnerTheme.dangerRose.withValues(alpha: 0.9) : const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${PartnerFinanceService.toBn(p.stock)}টি',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        color: out ? Colors.white : const Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                ),
                                if (qty > 0)
                                  Positioned(
                                    top: -4,
                                    left: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: PartnerTheme.primaryBlue,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 1.5),
                                      ),
                                      child: Text(
                                        PartnerFinanceService.toBn(qty),
                                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 5),

                            // Compact Product Name
                            Expanded(
                              child: Text(
                                p.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, height: 1.2),
                              ),
                            ),

                            // Bottom Row: Price + Compact - / + Controls
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    PartnerFinanceService.formatTaka(p.sellPrice),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                                  ),
                                ),
                                if (qty > 0) ...[
                                  const SizedBox(width: 2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () => _adjustCart(p, -1),
                                          child: const Icon(Icons.remove_circle, size: 17, color: PartnerTheme.primaryBlue),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 3),
                                          child: Text(
                                            PartnerFinanceService.toBn(qty),
                                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: PartnerTheme.primaryBlue),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () => _adjustCart(p, 1),
                                          child: const Icon(Icons.add_circle, size: 17, color: PartnerTheme.primaryBlue),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),

        // Image 3 Exact Floating Dark Cart Pill Bar
        if (_totalItemsCount > 0)
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: Row(
              children: [
                InkWell(
                  onTap: () => setState(() => _cart.clear()),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 48,
                    height: 54,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
                    ),
                    child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFDA4AF), size: 22),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: _openFullCheckoutPage,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${PartnerFinanceService.toBn(_totalItemsCount)}টি পণ্য', style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
                              Text(PartnerFinanceService.formatTaka(_cartSubtotal), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(color: PartnerTheme.primaryBlue, borderRadius: BorderRadius.circular(12)),
                            child: const Row(
                              children: [
                                Text('কার্ট', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                                SizedBox(width: 4),
                                Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _headerToolBtn({required IconData icon, required bool active, required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: active ? PartnerTheme.primaryBlue.withValues(alpha: 0.14) : Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? PartnerTheme.primaryBlue : (isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4))),
        ),
        child: Icon(icon, size: 20, color: active ? PartnerTheme.primaryBlue : null),
      ),
    );
  }
}
