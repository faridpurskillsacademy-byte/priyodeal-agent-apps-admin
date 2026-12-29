import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';
import 'add_supplier_product_screen.dart';

/// Persists which products belong to each supplier so opening a supplier's
/// profile/catalog ONLY shows that supplier's own products (never another
/// supplier's products).
class SupplierProductStore {
  static const String _key = 'supplier_product_links_v1';
  static const String _metaKey = 'product_supplier_meta_v1';

  static Future<Map<String, List<String>>> _loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        return map.map(
          (k, v) => MapEntry(
            k,
            (v as List<dynamic>).map((e) => '$e').toList(),
          ),
        );
      }
    } catch (_) {}
    return {};
  }

  static Future<Map<String, Map<String, String>>> _loadMeta() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_metaKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        return map.map(
          (k, v) => MapEntry(
            k,
            Map<String, String>.from(
              (v as Map).map((mk, mv) => MapEntry('$mk', '$mv')),
            ),
          ),
        );
      }
    } catch (_) {}
    return {};
  }

  static Future<void> setProductSupplier({
    String? productId,
    String? productName,
    required String supplierId,
    required String supplierName,
  }) async {
    final sId = supplierId.trim();
    final sName = supplierName.trim();
    if (sId.isEmpty && sName.isEmpty) return;
    final meta = await _loadMeta();
    final record = {'id': sId, 'name': sName};
    if (productId != null && productId.trim().isNotEmpty) {
      meta['id:${productId.trim()}'] = record;
    }
    if (productName != null && productName.trim().isNotEmpty) {
      meta['name:${productName.trim().toLowerCase()}'] = record;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_metaKey, jsonEncode(meta));
    } catch (_) {}
    if (sId.isNotEmpty) {
      await linkProduct(sId, productId: productId, productName: productName);
    }
  }

  static Future<Map<String, String>> loadAllProductSuppliers() async {
    final out = <String, String>{};
    // 1. Reverse-map from supplier_product_links_v1 using current parties
    final partyNames = {
      for (final p in PartnerFinanceService.parties)
        if (p.type == 'supplier') p.id: p.name,
    };
    final allLinks = await _loadAll();
    allLinks.forEach((suppId, keys) {
      final name = partyNames[suppId];
      if (name != null && name.isNotEmpty) {
        for (final k in keys) {
          out[k] = name;
        }
      }
    });
    // 2. Explicit product_supplier_meta_v1 overrides
    final meta = await _loadMeta();
    meta.forEach((k, v) {
      final name = v['name']?.trim() ?? '';
      if (name.isNotEmpty) {
        out[k] = name;
      }
    });
    return out;
  }

  static Future<Map<String, String>> loadAllProductSupplierIds() async {
    final out = <String, String>{};
    final allLinks = await _loadAll();
    allLinks.forEach((suppId, keys) {
      if (suppId.trim().isNotEmpty) {
        for (final k in keys) {
          out[k] = suppId;
        }
      }
    });
    final meta = await _loadMeta();
    meta.forEach((k, v) {
      final id = v['id']?.trim() ?? '';
      if (id.isNotEmpty) {
        out[k] = id;
      }
    });
    return out;
  }

  static Future<Set<String>> loadForSupplier(String supplierId) async {
    if (supplierId.trim().isEmpty) return {};
    final all = await _loadAll();
    return (all[supplierId] ?? const <String>[]).toSet();
  }

  static Future<void> linkProduct(
    String supplierId, {
    String? productId,
    String? productName,
  }) async {
    if (supplierId.trim().isEmpty) return;
    final all = await _loadAll();
    final set = (all[supplierId] ?? <String>[]).toSet();
    if (productId != null && productId.trim().isNotEmpty) {
      set.add('id:${productId.trim()}');
    }
    if (productName != null && productName.trim().isNotEmpty) {
      set.add('name:${productName.trim().toLowerCase()}');
    }
    all[supplierId] = set.toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(all));
    } catch (_) {}
  }
}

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
  Set<String> _linkedKeys = {};
  bool _loadingLinks = true;

  @override
  void initState() {
    super.initState();
    _cart = {
      for (final e in widget.initialCart.entries) e.key: Map<String, dynamic>.from(e.value),
    };
    _loadSupplierLinks();
  }

  Future<void> _loadSupplierLinks() async {
    final suppId = widget.supplier?.id ?? '';
    final saved = await SupplierProductStore.loadForSupplier(suppId);
    if (!mounted) return;
    setState(() {
      _linkedKeys = saved;
      _loadingLinks = false;
    });
  }

  bool _belongsToSupplier(BusinessProduct p) {
    final supp = widget.supplier;
    if (supp == null || supp.id.trim().isEmpty) return true;
    final idKey = 'id:${p.id.trim()}';
    final nameKey = 'name:${p.name.trim().toLowerCase()}';
    if (_linkedKeys.contains(idKey) || _linkedKeys.contains(nameKey)) {
      return true;
    }
    if (_cart.containsKey(p.id)) return true;

    // Also include products that have past purchase records strictly with THIS supplier
    final pNameLow = p.name.trim().toLowerCase();
    for (final t in PartnerFinanceService.transactions) {
      if (t.partyId != supp.id) continue;
      if (t.id.startsWith('RET-')) continue;
      final isPurchase = t.id.startsWith('PUR') ||
          t.note.contains('ক্রয়') ||
          t.note.contains('ক্রয়') ||
          t.note.toLowerCase().contains('purchase');
      if (!isPurchase) continue;
      if (pNameLow.isNotEmpty &&
          (t.note.toLowerCase().contains(pNameLow) ||
              t.customerName.toLowerCase().contains(pNameLow))) {
        return true;
      }
    }
    return false;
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
        title: Text(p.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
      MaterialPageRoute(
        builder: (_) => AddSupplierProductScreen(
          initialSupplierId: widget.supplier?.id,
          initialSupplierName: widget.supplier?.name,
        ),
      ),
    );
    if (entry == null) return;
    final prodId = '${entry['id'] ?? ''}'.trim();
    final prodName = '${entry['name'] ?? ''}'.trim();
    final suppId = '${entry['supplierId'] ?? widget.supplier?.id ?? ''}'.trim();
    final suppName =
        '${entry['supplierName'] ?? widget.supplier?.name ?? ''}'.trim();
    if (suppId.isNotEmpty || suppName.isNotEmpty) {
      await SupplierProductStore.setProductSupplier(
        productId: prodId,
        productName: prodName,
        supplierId: suppId,
        supplierName: suppName,
      );
      final updated = await SupplierProductStore.loadForSupplier(
        widget.supplier?.id ?? suppId,
      );
      if (mounted) {
        _linkedKeys = updated;
      }
    }
    final key = entry['key'] as String? ??
        (prodId.isNotEmpty ? prodId : 'new_${DateTime.now().millisecondsSinceEpoch}');
    if (mounted) {
      setState(() => _cart[key] = entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final qLow = _query.toLowerCase();
    final items = PartnerFinanceService.products.where((p) {
      if (!_belongsToSupplier(p)) return false;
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
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              onPressed: _addNewSupplierProductDialog,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
              label: const Text('নতুন পণ্য', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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
            child: _loadingLinks
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 48,
                                color: mutedCol.withValues(alpha: 0.6),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                widget.supplier != null
                                    ? '${widget.supplier!.name}-এর কোনো পণ্য এখনো যুক্ত নেই'
                                    : 'কোনো পণ্য পাওয়া যায়নি',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'এই সাপ্লায়ারের জন্য নতুন পণ্য যুক্ত করতে নিচের বাটনে ট্যাপ করুন',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: mutedCol),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: _addNewSupplierProductDialog,
                                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                                label: const Text(
                                  'নতুন পণ্য যুক্ত করুন',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: PartnerTheme.primaryBlue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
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
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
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
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue),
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
                            child: const Text('+ কার্ট', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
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
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue),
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
                      Text(PartnerFinanceService.formatTaka(totalCost), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, _cart),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('কার্ট নিয়ে ফিরুন ✓', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

