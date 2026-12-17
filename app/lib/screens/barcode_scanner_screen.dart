import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';

class BarcodeScannerScreen extends StatefulWidget {
  final VoidCallback? onGoToPos;

  const BarcodeScannerScreen({super.key, this.onGoToPos});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final _codeCtrl = TextEditingController();
  BusinessProduct? _foundProduct;
  String _lastQuery = '';

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _lookupCode(String raw) {
    final q = raw.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() {
        _foundProduct = null;
        _lastQuery = '';
      });
      return;
    }
    final exact = PartnerFinanceService.products.where(
      (p) => p.sku.toLowerCase() == q,
    );
    final partial = PartnerFinanceService.products.where(
      (p) => p.sku.toLowerCase().contains(q) || p.name.toLowerCase().contains(q),
    );
    setState(() {
      _lastQuery = raw.trim();
      _foundProduct = exact.isNotEmpty
          ? exact.first
          : (partial.isNotEmpty ? partial.first : null);
    });
  }

  void _showPrintableLabel(BusinessProduct p) {
    final shopName = PartnerFinanceService.activeOutletName.split(' (').first;
    String sizeKey = '38x25'; // '38x25' | '50x25' | '50x30' | 'custom'
    final wCtrl = TextEditingController(text: '38');
    final hCtrl = TextEditingController(text: '25');
    int copies = 1;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final wMm = (double.tryParse(wCtrl.text.trim()) ?? 38).clamp(20.0, 100.0);
          final hMm = (double.tryParse(hCtrl.text.trim()) ?? 25).clamp(15.0, 80.0);
          // Visual preview dimensions scaled proportionally (approx 3.8px per mm)
          final previewW = (wMm * 4.2).clamp(150.0, 260.0);
          final barH = (hMm * 1.15).clamp(24.0, 56.0);

          Widget sizeChip(String key, String label, int w, int h) {
            final sel = sizeKey == key;
            return ChoiceChip(
              label: Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: sel ? Colors.white : null)),
              selected: sel,
              selectedColor: PartnerTheme.primaryBlue,
              onSelected: (_) => setDlgState(() {
                sizeKey = key;
                if (key != 'custom') {
                  wCtrl.text = '$w';
                  hCtrl.text = '$h';
                }
              }),
            );
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('প্রিন্টেবল বারকোড স্টিকার', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Size Preset Chips
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      sizeChip('38x25', '৩৮×২৫ mm (ছোট)', 38, 25),
                      sizeChip('50x25', '৫০×২৫ mm', 50, 25),
                      sizeChip('50x30', '৫০×৩০ mm', 50, 30),
                      sizeChip('custom', 'কাস্টম সাইজ', wMm.round(), hMm.round()),
                    ],
                  ),
                  if (sizeKey == 'custom') ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: wCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setDlgState(() {}),
                            decoration: const InputDecoration(labelText: 'প্রস্থ (mm)', border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: hCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setDlgState(() {}),
                            decoration: const InputDecoration(labelText: 'উচ্চতা (mm)', border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),

                  // Live Scaled Compact Sticker Preview
                  Center(
                    child: Container(
                      width: previewW,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF94A3B8), width: 1.2),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            shopName,
                            style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            p.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          SizedBox(
                            height: barH,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: ProductBarcodePainter(code: p.sku, color: const Color(0xFF0F172A)),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            p.sku,
                            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'মূল্য: ${PartnerFinanceService.formatTaka(p.sellPrice)}',
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'স্টিকার সাইজ: ${wMm.round()} × ${hMm.round()} mm',
                    style: const TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),

                  // Copies Stepper
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('কপি সংখ্যা:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline_rounded, size: 22),
                        onPressed: copies > 1 ? () => setDlgState(() => copies--) : null,
                      ),
                      Text(PartnerFinanceService.toBn(copies), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
                        onPressed: () => setDlgState(() => copies++),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${p.name} | ${p.sku} | ${PartnerFinanceService.formatTaka(p.sellPrice)} (${wMm.round()}x${hMm.round()}mm × $copies)'));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('বারকোড PDF-এর API এখনো আসেনি (API pending)'),
                      backgroundColor: PartnerTheme.primaryEmerald,
                    ),
                  );
                },
                child: const Text('PDF / সেভ'),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('প্রিন্টারের সংযোগ এখনো আসেনি (API pending)'),
                      backgroundColor: PartnerTheme.primaryBlue,
                    ),
                  );
                },
                icon: const Icon(Icons.print_rounded, size: 16),
                label: const Text('প্রিন্ট করুন'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final products = PartnerFinanceService.products;

    return Scaffold(
      appBar: AppBar(
        title: const Text('বারকোড স্ক্যান ও লেবেল', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Sleek Camera Scanner Viewfinder Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: PartnerTheme.primaryBlue, width: 2),
              ),
              child: Column(
                children: [
                  const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 54),
                  const SizedBox(height: 8),
                  const Text(
                    'দ্রুত বারকোড স্ক্যান করুন',
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'পণ্যের গায়ের বারকোড ক্যামেরার সামনে ধরুন বা নিচে কোড লিখুন',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          onSubmitted: _lookupCode,
                          onChanged: _lookupCode,
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                          decoration: InputDecoration(
                            hintText: 'বারকোড / SKU লিখুন (যেমন: OIL-101)',
                            hintStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                            prefixIcon: const Icon(Icons.qr_code_2_rounded, color: Colors.white70, size: 20),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.1),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          if (_codeCtrl.text.trim().isNotEmpty) {
                            _lookupCode(_codeCtrl.text);
                          } else if (products.isNotEmpty) {
                            _codeCtrl.text = products.first.sku;
                            _lookupCode(products.first.sku);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: PartnerTheme.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('স্ক্যান', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. Scanned Product Details Card
            if (_foundProduct != null) ...[
              _buildFoundProductCard(_foundProduct!, cardBg, borderCol, mutedCol, isDark),
              const SizedBox(height: 18),
            ] else if (_lastQuery.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: PartnerTheme.dangerRose.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: PartnerTheme.dangerRose.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '"$_lastQuery" বারকোডে কোনো পণ্য পাওয়া যায়নি',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: PartnerTheme.dangerRose),
                ),
              ),
              const SizedBox(height: 18),
            ],

            // 3. Quick Printable Barcode Labels for All Products
            Text(
              'সব পণ্যের প্রিন্টেবল বারকোড (${PartnerFinanceService.toBn(products.length)})',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: mutedCol),
            ),
            const SizedBox(height: 10),
            ...products.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: ListTile(
                    onTap: () {
                      _codeCtrl.text = p.sku;
                      _lookupCode(p.sku);
                    },
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ProductImageThumb(
                        imagePath: p.imageAsset?.isNotEmpty == true
                            ? p.imageAsset!
                            : PartnerFinanceService.defaultImageForProduct(p.name, p.category),
                        width: 44,
                        height: 44,
                      ),
                    ),
                    title: Text(p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('SKU: ${p.sku} • ${PartnerFinanceService.formatTaka(p.sellPrice)}', style: TextStyle(fontSize: 11, color: mutedCol)),
                    trailing: OutlinedButton.icon(
                      onPressed: () => _showPrintableLabel(p),
                      icon: const Icon(Icons.print_rounded, size: 15),
                      label: const Text('লেবেল', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: const Size(0, 34),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildFoundProductCard(BusinessProduct p, Color cardBg, Color borderCol, Color mutedCol, bool isDark) {
    final imgPath = p.imageAsset?.isNotEmpty == true
        ? p.imageAsset!
        : PartnerFinanceService.defaultImageForProduct(p.name, p.category);
    final profit = p.sellPrice - p.buyPrice;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PartnerTheme.primaryEmerald, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ProductImageThumb(imagePath: imgPath, width: 60, height: 60),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text('${p.category} • বারকোড: ${p.sku}', style: TextStyle(fontSize: 11, color: mutedCol, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _infoPill('ক্রয় দর', PartnerFinanceService.formatTaka(p.buyPrice), PartnerTheme.primaryIndigo),
              const SizedBox(width: 8),
              _infoPill('বিক্রয় দর', PartnerFinanceService.formatTaka(p.sellPrice), PartnerTheme.primaryBlue),
              const SizedBox(width: 8),
              _infoPill('মজুদ', '${PartnerFinanceService.toBn(p.stock)} ${p.unit}', PartnerTheme.primaryEmerald),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'প্রতি ${p.unit}-এ লাভ: ${PartnerFinanceService.formatTaka(profit)}',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: PartnerTheme.primaryEmerald),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showPrintableLabel(p),
                  icon: const Icon(Icons.print_rounded, size: 17),
                  label: const Text('লেবেল প্রিন্ট', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              if (widget.onGoToPos != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onGoToPos!();
                    },
                    icon: const Icon(Icons.point_of_sale_rounded, size: 17),
                    label: const Text('POS বিক্রি', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoPill(String label, String val, Color col) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: col.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: col)),
            const SizedBox(height: 2),
            Text(val, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: col), overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class ProductBarcodePainter extends CustomPainter {
  final String code;
  final Color color;

  ProductBarcodePainter({required this.code, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final units = <int>[];
    for (final ch in code.codeUnits) {
      units.add((ch % 3) + 1);
      units.add(((ch ~/ 3) % 2) + 1);
    }
    if (units.isEmpty) return;
    final totalWeight = units.fold<int>(0, (s, w) => s + w);
    final unitW = size.width / totalWeight;
    double x = 0;
    for (int i = 0; i < units.length; i++) {
      final w = units[i] * unitW;
      if (i.isEven) {
        canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      }
      x += w;
    }
  }

  @override
  bool shouldRepaint(covariant ProductBarcodePainter old) =>
      old.code != code || old.color != color;
}
