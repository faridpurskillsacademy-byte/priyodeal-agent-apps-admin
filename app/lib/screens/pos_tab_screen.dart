import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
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
  final stt.SpeechToText _speech = stt.SpeechToText();
  final Map<String, int> _cart = {};
  String _searchQuery = '';
  String _selectedCat = 'সব';
  bool _catExpanded = false;
  bool _stockOnly = false;
  bool _speechReady = false;
  bool _isListening = false;

  @override
  void dispose() {
    _speech.stop();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (err) {
          if (!mounted) return;
          setState(() => _isListening = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('ভয়েস সার্চ চালু করা যায়নি: ${err.errorMsg}')),
          );
        },
      );
    }

    if (!_speechReady) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('এই ডিভাইসে ভয়েস সার্চ সাপোর্ট নেই বা মাইক্রোফোন অনুমতি নেই!')),
      );
      return;
    }

    String? localeId;
    try {
      final locales = await _speech.locales();
      final bn = locales.where((l) => l.localeId.toLowerCase().startsWith('bn'));
      if (bn.isNotEmpty) localeId = bn.first.localeId;
    } catch (_) {}

    if (!mounted) return;
    setState(() => _isListening = true);
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: localeId,
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (res) {
        if (!mounted) return;
        final words = res.recognizedWords.trim();
        setState(() {
          _searchCtrl.text = words;
          _searchCtrl.selection = TextSelection.collapsed(offset: words.length);
          _searchQuery = words;
          if (res.finalResult) {
            _isListening = false;
          }
        });
      },
    );
  }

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

  Future<void> _openBarcodeScanner() async {
    final scannedCode = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _PosBarcodeScannerPage()),
    );
    if (scannedCode == null || scannedCode.trim().isEmpty || !mounted) return;
    await _handleScannedCode(scannedCode.trim());
  }

  Future<void> _handleScannedCode(String rawCode) async {
    final q = rawCode.toLowerCase();
    final exact = PartnerFinanceService.products.where(
      (p) => p.barcode.toLowerCase() == q || p.sku.toLowerCase() == q,
    );
    final partial = PartnerFinanceService.products.where(
      (p) =>
          p.barcode.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q) ||
          p.name.toLowerCase().contains(q),
    );
    final target = exact.isNotEmpty
        ? exact.first
        : (partial.isNotEmpty ? partial.first : null);

    if (target == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$rawCode" কোডের কোনো পণ্য পাওয়া যায়নি!'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }

    if (target.stock <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${target.name} স্টকে নেই!'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }

    final beforeQty = _cartQtyTotal(target);
    await _adjustCart(target, 1);
    if (!mounted) return;
    if (_cartQtyTotal(target) > beforeQty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${target.name} কার্টে যোগ হয়েছে!'),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
    }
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
            // Header: বিক্রি + Outlet + Stock Filter Pill + Barcode Scanner Button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('বিক্রি', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                        Text(PartnerFinanceService.activeOutletName, style: const TextStyle(fontSize: 11, color: Colors.grey), overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _stockOnly = !_stockOnly),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: _stockOnly ? PartnerTheme.primaryBlue.withValues(alpha: 0.12) : cardBg,
                        borderRadius: BorderRadius.circular(12),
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
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _openBarcodeScanner,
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

            // Single-Line Pill Row (Left = Category Pill showing selected name, Right = Rounded Search Pill with Mic Icon inside)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      // Left Pill: Category Dropdown Trigger (displays selected category name directly)
                      InkWell(
                        onTap: () => setState(() => _catExpanded = !_catExpanded),
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          height: 44,
                          constraints: const BoxConstraints(maxWidth: 136),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: _catExpanded ? PartnerTheme.primaryBlue : borderCol,
                            ),
                            boxShadow: isDark
                                ? null
                                : const [
                                    BoxShadow(
                                      color: Color(0x0A0F172A),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.category_outlined, size: 16, color: PartnerTheme.primaryBlue),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _selectedCat,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                _catExpanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: PartnerTheme.primaryBlue,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Right Pill: Rounded Search Bar with Voice Mic Icon inside on the right
                      Expanded(
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: _isListening ? PartnerTheme.dangerRose : borderCol,
                            ),
                            boxShadow: isDark
                                ? null
                                : const [
                                    BoxShadow(
                                      color: Color(0x0A0F172A),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                          ),
                          alignment: Alignment.center,
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _searchQuery = v.trim()),
                            style: const TextStyle(fontSize: 12.5),
                            decoration: InputDecoration(
                              hintText: _isListening ? 'শুনছি... বলুন' : 'পণ্য খুঁজুন...',
                              hintStyle: TextStyle(
                                fontSize: 12.5,
                                color: _isListening ? PartnerTheme.dangerRose : Colors.grey,
                                fontWeight: _isListening ? FontWeight.w700 : null,
                              ),
                              prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Colors.grey),
                              prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_searchQuery.isNotEmpty)
                                    InkWell(
                                      onTap: () => setState(() {
                                        _searchCtrl.clear();
                                        _searchQuery = '';
                                      }),
                                      borderRadius: BorderRadius.circular(14),
                                      child: const Padding(
                                        padding: EdgeInsets.all(6),
                                        child: Icon(Icons.close_rounded, size: 16, color: Colors.grey),
                                      ),
                                    ),
                                  InkWell(
                                    onTap: _toggleVoiceSearch,
                                    borderRadius: BorderRadius.circular(18),
                                    child: Container(
                                      margin: const EdgeInsets.only(right: 6),
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: _isListening
                                            ? PartnerTheme.dangerRose.withValues(alpha: 0.14)
                                            : Colors.transparent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                                        size: 20,
                                        color: _isListening ? PartnerTheme.dangerRose : const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: _catExpanded
                        ? Container(
                            margin: const EdgeInsets.only(top: 6),
                            constraints: const BoxConstraints(maxHeight: 220),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: PartnerTheme.primaryBlue.withValues(alpha: 0.4)),
                              boxShadow: isDark
                                  ? null
                                  : const [
                                      BoxShadow(
                                        color: Color(0x140F172A),
                                        blurRadius: 12,
                                        offset: Offset(0, 4),
                                      ),
                                    ],
                            ),
                            clipBehavior: Clip.antiAlias,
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
                                              fontWeight: sel ? FontWeight.w600 : FontWeight.w600,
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
                          )
                        : const SizedBox.shrink(),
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
                  mainAxisExtent: 152,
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
                                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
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
                                        fontWeight: FontWeight.w600,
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
                                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),

                            // Tight Product Name + Size + Price block
                            Text(
                              p.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                              ),
                            ),
                            Builder(
                              builder: (_) {
                                final sizeLabel = p.hasSizeStock
                                    ? p.orderedSizes
                                        .where((s) => (p.sizeStock[s] ?? 0) > 0)
                                        .join(', ')
                                    : (p.size.trim().isNotEmpty
                                        ? p.size.trim()
                                        : p.weight.trim());
                                if (sizeLabel.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 1.5),
                                  child: Text(
                                    'সাইজ: $sizeLabel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 3),

                            // Bottom Row: Price + Compact - / + Controls
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    PartnerFinanceService.formatTaka(p.sellPrice),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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
                                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue),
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
                              Text(PartnerFinanceService.formatTaka(_cartSubtotal), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(color: PartnerTheme.primaryBlue, borderRadius: BorderRadius.circular(12)),
                            child: const Row(
                              children: [
                                Text('কার্ট', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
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
}

class _PosBarcodeScannerPage extends StatefulWidget {
  const _PosBarcodeScannerPage();

  @override
  State<_PosBarcodeScannerPage> createState() => _PosBarcodeScannerPageState();
}

class _PosBarcodeScannerPageState extends State<_PosBarcodeScannerPage> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualCtrl = TextEditingController();
  bool _handled = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        _handled = true;
        Navigator.pop(context, raw);
        return;
      }
    }
  }

  void _submitManual() {
    final code = _manualCtrl.text.trim();
    if (code.isEmpty || _handled) return;
    _handled = true;
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'বারকোড স্ক্যান করুন',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'ফ্ল্যাশ',
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: _torchOn ? Colors.amber : Colors.white,
            ),
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _torchOn = !_torchOn);
            },
          ),
          IconButton(
            tooltip: 'ক্যামেরা বদলান',
            icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam_off_rounded,
                            color: Colors.white70,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'ক্যামেরা চালু করা যায়নি: ${error.errorDetails?.message ?? error.errorCode.name}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'নিচের বক্সে ম্যানুয়ালি বারকোড বা SKU লিখতে পারেন।',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 260,
                      height: 160,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: PartnerTheme.primaryBlue,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  left: 16,
                  right: 16,
                  bottom: 20,
                  child: IgnorePointer(
                    child: Text(
                      'ফ্রেমের ভেতর পণ্যের বারকোড বা QR কোড ধরুন',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: const Color(0xFF0F172A),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _submitManual(),
                      decoration: InputDecoration(
                        hintText: 'অথবা বারকোড / SKU লিখুন...',
                        hintStyle: const TextStyle(color: Colors.white54, fontSize: 12.5),
                        filled: true,
                        fillColor: const Color(0xFF1E293B),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _submitManual,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('যোগ করুন', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
