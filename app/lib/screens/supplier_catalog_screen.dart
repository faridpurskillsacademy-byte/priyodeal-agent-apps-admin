import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';
import 'add_supplier_product_screen.dart';

class SupplierCatalogScreen extends StatefulWidget {
  final BusinessParty? supplier;
  final Map<String, Map<String, dynamic>> initialCart;

  const SupplierCatalogScreen({
    super.key,
    required this.supplier,
    required this.initialCart,
  });

  @override
  State<SupplierCatalogScreen> createState() => _SupplierCatalogScreenState();
}

class _SupplierCatalogScreenState extends State<SupplierCatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  late final Map<String, Map<String, dynamic>> _cart;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _cart = {
      for (final e in widget.initialCart.entries) e.key: Map<String, dynamic>.from(e.value),
    };
  }

  void _adjustProduct(BusinessProduct p, int delta) {
    setState(() {
      final existing = _cart[p.id];
      final curQty = (existing?['qty'] as num?)?.toInt() ?? 0;
      final next = (curQty + delta).clamp(0, 99999);
      if (next <= 0) {
        _cart.remove(p.id);
      } else {
        _cart[p.id] = {
          'id': p.id,
          'name': p.name,
          'unit': p.unit,
          'buyPrice': (existing?['buyPrice'] as num?)?.toDouble() ?? p.buyPrice,
          'qty': next.toDouble(),
          'imageAsset': p.imageAsset ?? PartnerFinanceService.defaultImageForProduct(p.name, p.category),
        };
      }
    });
  }

  Future<void> _editRateDialog(BusinessProduct p) async {
    final cur = _cart[p.id];
    final qtyCtrl = TextEditingController(text: (((cur?['qty'] as num?)?.toInt()) ?? 5).toString());
    final rateCtrl = TextEditingController(text: (((cur?['buyPrice'] as num?)?.toDouble()) ?? p.buyPrice).toStringAsFixed(0));

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(p.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'পরিমাণ (${p.unit})', border: const OutlineInputBorder(), isDense: true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: rateCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'পাইকারি ক্রয় দর (৳)', prefixText: '৳ ', border: OutlineInputBorder(), isDense: true),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () {
              final q = (int.tryParse(qtyCtrl.text.trim()) ?? 1).clamp(1, 99999);
              final r = (double.tryParse(rateCtrl.text.trim()) ?? p.buyPrice).clamp(0.0, 9999999.0);
              setState(() {
                _cart[p.id] = {
                  'id': p.id,
                  'name': p.name,
                  'unit': p.unit,
                  'buyPrice': r,
                  'qty': q.toDouble(),
                  'imageAsset': p.imageAsset ?? PartnerFinanceService.defaultImageForProduct(p.name, p.category),
                };
              });
              Navigator.pop(ctx);
            },
            child: const Text('কার্টে যোগ ✓'),
          ),
        ],
      ),
    );
  }

  Future<void> _addNewSupplierProductDialog() async {
    final entry = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const AddSupplierProductScreen()),
    );
    if (entry == null) return;
    final key = entry['key'] as String? ??
        'new_${DateTime.now().millisecondsSinceEpoch}';
    setState(() => _cart[key] = entry);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final qLow = _query.toLowerCase();
    final items = PartnerFinanceService.products.where((p) {
      if (qLow.isEmpty) return true;
      return p.name.toLowerCase().contains(qLow) ||
          p.category.toLowerCase().contains(qLow) ||
          p.sku.toLowerCase().contains(qLow);
    }).toList();

    final totalCount = _cart.values.fold<int>(0, (s, v) => s + ((v['qty'] as num?)?.toInt() ?? 0));
    final totalCost = _cart.values.fold<double>(
      0,
      (s, v) => s + (((v['buyPrice'] as num?)?.toDouble() ?? 0) * ((v['qty'] as num?)?.toDouble() ?? 0)),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.supplier?.name ?? 'সাপ্লায়ার পণ্য ক্যাটালগ',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              onPressed: _addNewSupplierProductDialog,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
              label: const Text('নতুন পণ্য', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              style: TextButton.styleFrom(
                backgroundColor: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: 'পণ্য খুঁজুন...',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 17),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: cardBg,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderCol)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderCol)),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final p = items[i];
                final entry = _cart[p.id];
                final qty = (entry?['qty'] as num?)?.toInt() ?? 0;
                final rate = (entry?['buyPrice'] as num?)?.toDouble() ?? p.buyPrice;
                final imgPath = (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                    ? p.imageAsset!
                    : PartnerFinanceService.defaultImageForProduct(p.name, p.category);
                final lowStock = p.stock <= 5;

                return InkWell(
                  onTap: () => _editRateDialog(p),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: qty > 0 ? PartnerTheme.primaryBlue : borderCol,
                        width: qty > 0 ? 1.6 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF6F9FC),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ProductImageThumb(imagePath: imgPath),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (lowStock ? PartnerTheme.dangerRose : PartnerTheme.primaryEmerald).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'মজুদ: ${PartnerFinanceService.toBn(p.stock)} ${p.unit}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: lowStock ? PartnerTheme.dangerRose : PartnerTheme.primaryEmerald,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      p.category,
                                      style: TextStyle(fontSize: 10.5, color: mutedCol),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${PartnerFinanceService.formatTaka(rate)} / ${p.unit}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: PartnerTheme.primaryBlue),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (qty == 0)
                          ElevatedButton(
                            onPressed: () => _adjustProduct(p, 5),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                              foregroundColor: PartnerTheme.primaryBlue,
                              elevation: 0,
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('+ কার্ট', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                            decoration: BoxDecoration(
                              color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () => _adjustProduct(p, -1),
                                  child: const Icon(Icons.remove_circle_rounded, size: 24, color: PartnerTheme.primaryBlue),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  child: Text(
                                    PartnerFinanceService.toBn(qty),
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: PartnerTheme.primaryBlue),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _adjustProduct(p, 1),
                                  child: const Icon(Icons.add_circle_rounded, size: 24, color: PartnerTheme.primaryBlue),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(top: BorderSide(color: borderCol)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${PartnerFinanceService.toBn(_cart.length)}টি আইটেম (${PartnerFinanceService.toBn(totalCount)} পিস)', style: TextStyle(fontSize: 11, color: mutedCol)),
                      Text(PartnerFinanceService.formatTaka(totalCost), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, _cart),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('কার্ট নিয়ে ফিরুন ✓', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

