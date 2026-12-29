import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/withdraw_password_guard.dart';
import '../widgets/product_image_thumb.dart';
import 'add_supplier_product_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 1. ONLINE PRODUCT CATALOG MANAGER (অনলাইন পণ্য ম্যানেজমেন্ট)
// ─────────────────────────────────────────────────────────────────────────────
class OnlineCatalogScreen extends StatefulWidget {
  const OnlineCatalogScreen({super.key});

  static const String hiddenIdsKey = 'online_hidden_product_ids_v1';

  @override
  State<OnlineCatalogScreen> createState() => _OnlineCatalogScreenState();
}

class _OnlineCatalogScreenState extends State<OnlineCatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _search = '';
  bool _onlyActive = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {}

  Future<void> _toggleProduct(String id, bool visibleOnline) async {
    // Online visibility has no API endpoint yet.
    ApiService.showNotice(ApiPendingException().message);
  }

  Future<void> _editOnlineProduct(BusinessProduct p) async {
    final entry = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AddSupplierProductScreen(
          title: 'পণ্য এডিট করুন',
          buttonLabel: 'আপডেট করুন',
          editingProduct: p,
        ),
      ),
    );
    if (entry == null || !mounted) return;
    final b = (entry['buyPrice'] as num?)?.toDouble() ?? p.buyPrice;
    final s = (entry['sellPrice'] as num?)?.toDouble() ?? p.sellPrice;
    final st = (entry['qty'] as num?)?.toDouble() ?? p.stock;
    final updatedName = (entry['name'] as String?)?.trim();
    final updatedCat = (entry['category'] as String?)?.trim();
    final updatedUnit = (entry['unit'] as String?)?.trim();
    final extra = (entry['extra'] is Map)
        ? Map<String, dynamic>.from(entry['extra'] as Map)
        : <String, dynamic>{};
    try {
      await PartnerFinanceService.updateProduct(
        p,
        name: (updatedName != null && updatedName.isNotEmpty)
            ? updatedName
            : null,
        category: (updatedCat != null && updatedCat.isNotEmpty)
            ? updatedCat
            : null,
        unit: (updatedUnit != null && updatedUnit.isNotEmpty)
            ? updatedUnit
            : null,
        buyPrice: b,
        sellPrice: s,
        stock: st,
        extra: extra,
      );
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${p.name} সফলভাবে আপডেট হয়েছে!'),
            backgroundColor: PartnerTheme.primaryEmerald,
          ),
        );
      }
    } catch (e) {
      ApiService.showNotice(e.toString());
    }
  }

  Future<void> _addNewOnlineProduct() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => const AddSupplierProductScreen(
          title: 'নতুন অনলাইন পণ্য',
          buttonLabel: 'অনলাইনে যুক্ত করুন',
        ),
      ),
    );
    if (result != null && mounted) {
      final ok = await PartnerFinanceService.addQuickProduct(
        name: result['name'] as String,
        unit: result['unit'] as String,
        buyPrice: (result['buyPrice'] as num).toDouble(),
        sellPrice: (result['sellPrice'] as num).toDouble(),
        stock: (result['qty'] as num).toDouble(),
        category: result['category'] as String,
        sku: result['sku'] as String?,
        imageAsset: result['imageAsset'] as String?,
        extra: (result['extra'] as Map?)?.cast<String, dynamic>(),
        minAlertStock: (result['minAlertStock'] as num?)?.round(),
      );
      if (mounted && ok) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${result['name']} পণ্য তালিকায় যুক্ত হয়েছে!'),
            backgroundColor: PartnerTheme.primaryEmerald,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final q = _search.toLowerCase();
    final all = PartnerFinanceService.products;
    final activeCount = all.where((p) => p.isActive && p.stock > 0).length;
    final filtered = all.where((p) {
      final isOnline = p.isActive;
      if (_onlyActive && !isOnline) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'অনলাইন পণ্য ক্যাটালগ',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryBlue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'সক্রিয় পণ্য (স্টকসহ): ${PartnerFinanceService.toBn(activeCount)} / ${PartnerFinanceService.toBn(all.length)}টি',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _onlyActive = !_onlyActive),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _onlyActive
                                ? PartnerTheme.primaryBlue
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: PartnerTheme.primaryBlue),
                          ),
                          child: Text(
                            _onlyActive ? 'শুধু লাইভ ✓' : 'সব পণ্য',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _onlyActive
                                  ? Colors.white
                                  : PartnerTheme.primaryBlue,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _search = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'অনলাইন পণ্য খুঁজুন...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderCol),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 88),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final p = filtered[i];
                final isOnline = p.isActive;
                final img = (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                    ? p.imageAsset!
                    : PartnerFinanceService.defaultImageForProduct(
                        p.name,
                        p.category,
                      );
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _editOnlineProduct(p),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isOnline
                            ? borderCol
                            : borderCol.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: ProductImageThumb(
                              imagePath: img,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${PartnerFinanceService.formatTaka(p.sellPrice)} • স্টক: ${PartnerFinanceService.toBn(p.stock)} ${p.unit}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: mutedCol,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            Switch(
                              value: isOnline,
                              activeThumbColor: PartnerTheme.primaryEmerald,
                              onChanged: (v) => _toggleProduct(p.id, v),
                            ),
                            Text(
                              isOnline ? 'সক্রিয়' : 'বন্ধ',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: isOnline
                                    ? PartnerTheme.primaryEmerald
                                    : mutedCol,
                              ),
                            ),
                          ],
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'এডিট',
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.more_vert_rounded,
                            size: 20,
                            color: mutedCol,
                          ),
                          onSelected: (val) {
                            if (val == 'edit') {
                              _editOnlineProduct(p);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                  SizedBox(width: 8),
                                  Text('পণ্য এডিট করুন'),
                                ],
                              ),
                            ),
                          ],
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addNewOnlineProduct,
        backgroundColor: const Color(0xFF0A3D7A),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'নতুন অনলাইন পণ্য',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. COURIER & DELIVERY ZONE MANAGER (কুরিয়ার ও ডেলিভারি সেটিংস)
// ─────────────────────────────────────────────────────────────────────────────
class OnlineCourierScreen extends StatefulWidget {
  const OnlineCourierScreen({super.key});

  @override
  State<OnlineCourierScreen> createState() => _OnlineCourierScreenState();
}

class _OnlineCourierScreenState extends State<OnlineCourierScreen> {
  final _insideDhakaCtrl = TextEditingController();
  final _outsideDhakaCtrl = TextEditingController();
  final _freeMinCtrl = TextEditingController();
  // Courier partners are not in the API yet — all start off/unknown,
  // toggling shows API-pending instead of fake-saving.
  final Map<String, bool> _couriers = {
    'PriyoDeal Express (নিজস্ব রাইডার)': false,
    'Steadfast Courier': false,
    'Pathao Courier': false,
    'RedX Delivery': false,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final st = PartnerFinanceService.settings;
    String v(List<String> keys) {
      for (final k in keys) {
        if (st[k] != null) return st[k].toString();
      }
      return '';
    }

    setState(() {
      _insideDhakaCtrl.text = v([
        'delivery_inside_dhaka',
        'inside_dhaka_charge',
      ]);
      _outsideDhakaCtrl.text = v([
        'delivery_outside_dhaka',
        'outside_dhaka_charge',
      ]);
      _freeMinCtrl.text = v(['free_delivery_min', 'free_delivery_amount']);
    });
  }

  Future<void> _save() async {
    ApiService.showNotice(ApiPendingException().message);
  }

  @override
  void dispose() {
    _insideDhakaCtrl.dispose();
    _outsideDhakaCtrl.dispose();
    _freeMinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'কুরিয়ার ও ডেলিভারি',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'ডেলিভারি চার্জ সেটআপ',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _insideDhakaCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'ঢাকার ভেতরে (৳)',
                            prefixText: '৳ ',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _outsideDhakaCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'ঢাকার বাইরে (৳)',
                            prefixText: '৳ ',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _freeMinCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'ফ্রি ডেলিভারি ন্যূনতম অর্ডার (৳)',
                      prefixText: '৳ ',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'সক্রিয় কুরিয়ার পার্টনার',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: _couriers.entries.map((e) {
                    return SwitchListTile(
                      dense: true,
                      secondary: const Icon(
                        Icons.local_shipping_outlined,
                        color: PartnerTheme.primaryBlue,
                        size: 20,
                      ),
                      title: Text(
                        e.key,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        e.value
                            ? 'অর্ডার ডিসপ্যাচে যুক্ত আছে'
                            : 'API থেকে অবস্থা আসেনি',
                        style: const TextStyle(fontSize: 11),
                      ),
                      value: e.value,
                      onChanged: (v) =>
                          ApiService.showNotice(ApiPendingException().message),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A3D7A),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: const Text(
                'সেটিংস সেভ করুন',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. ONLINE OFFERS & COUPONS (অফার ও কুপন ম্যানেজমেন্ট)
// ─────────────────────────────────────────────────────────────────────────────
class OnlineCouponsScreen extends StatefulWidget {
  const OnlineCouponsScreen({super.key});

  @override
  State<OnlineCouponsScreen> createState() => _OnlineCouponsScreenState();
}

class _OnlineCouponsScreenState extends State<OnlineCouponsScreen> {
  List<Map<String, dynamic>> _coupons = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {}

  Future<void> _save() async {
    ApiService.showNotice(ApiPendingException().message);
    if (mounted) setState(() => _coupons = []);
  }

  Future<void> _addCouponDialog() async {
    final codeCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final discCtrl = TextEditingController();
    final minCtrl = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'নতুন কুপন / অফার তৈরি করুন',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'কুপন কোড * (যেমন: EID100)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'অফারের শিরোনাম',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: discCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ছাড় (৳ বা %)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: minCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'ন্যূনতম বিল (৳)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () {
              if (codeCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('তৈরি করুন'),
          ),
        ],
      ),
    );
    if (created == true && mounted) {
      // No coupons endpoint — never show a coupon as created.
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'অফার ও কুপন',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView.separated(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
        itemCount: _coupons.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final c = _coupons[i];
          final active = c['active'] == true;
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: active
                    ? PartnerTheme.primaryIndigo.withValues(alpha: 0.45)
                    : borderCol,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: (active ? PartnerTheme.primaryIndigo : mutedCol)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${c['discount']}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: active ? PartnerTheme.primaryIndigo : mutedCol,
                        ),
                      ),
                      const Text(
                        'ছাড়',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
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
                      Row(
                        children: [
                          Text(
                            '${c['code']}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(
                                ClipboardData(text: '${c['code']}'),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'কুপন কোড "${c['code']}" কপি হয়েছে!',
                                  ),
                                ),
                              );
                            },
                            child: const Icon(
                              Icons.copy_rounded,
                              size: 14,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${c['title']}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'ন্যূনতম অর্ডার: ${PartnerFinanceService.formatTaka((c['minOrder'] as num).toDouble())}',
                        style: TextStyle(fontSize: 10.5, color: mutedCol),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: active,
                  activeThumbColor: PartnerTheme.primaryEmerald,
                  onChanged: (v) async {
                    setState(() => c['active'] = v);
                    await _save();
                  },
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCouponDialog,
        backgroundColor: PartnerTheme.primaryIndigo,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.local_offer_outlined),
        label: const Text(
          'নতুন কুপন',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. ONLINE PAYOUT & SETTLEMENT (পেআউট ও সেটেলমেন্ট)
// ─────────────────────────────────────────────────────────────────────────────
class OnlinePayoutScreen extends StatefulWidget {
  const OnlinePayoutScreen({super.key});

  @override
  State<OnlinePayoutScreen> createState() => _OnlinePayoutScreenState();
}

class _OnlinePayoutScreenState extends State<OnlinePayoutScreen> {
  final List<Map<String, dynamic>> _payouts = [];
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'সব'; // সব, সম্পন্ন, পেন্ডিং, বিকাশ, নগদ, ব্যাংক
  DateTimeRange? _customRange;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static const String _payoutStorageKey = 'online_payout_requests_v1';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_payoutStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final loaded = decoded.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          final iso = '${map['rawDateIso'] ?? ''}';
          map['rawDate'] = DateTime.tryParse(iso) ?? DateTime.now();
          return map;
        }).toList();
        if (mounted) {
          setState(() {
            _payouts
              ..clear()
              ..addAll(loaded);
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _savePayouts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serializable = _payouts.map((m) {
        final copy = Map<String, dynamic>.from(m);
        final dt = copy.remove('rawDate');
        if (dt is DateTime) {
          copy['rawDateIso'] = dt.toIso8601String();
        }
        return copy;
      }).toList();
      await prefs.setString(_payoutStorageKey, jsonEncode(serializable));
    } catch (_) {}
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      confirmText: 'প্রয়োগ করুন',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() => _customRange = picked);
    }
  }

  List<Map<String, dynamic>> _filteredEntries() {
    final q = _searchQuery.trim().toLowerCase();
    final combined = <Map<String, dynamic>>[
      ..._payouts,
      ...PartnerFinanceService.onlineOrders
          .where((o) => o.status == OrderStatus.completed)
          .map((o) => {
                'id': o.orderId,
                'method': o.isPrepaid ? 'অনলাইন প্রিপেইড' : 'ক্যাশ অন ডেলিভারি',
                'customer': o.customerName,
                'date': PartnerFinanceService.formatBnDate(o.date ?? DateTime.now()),
                'rawDate': o.date ?? DateTime.now(),
                'amount': o.merchantPayable,
                'status': 'সম্পন্ন',
              }),
    ];

    return combined.where((p) {
      final status = (p['status'] ?? '').toString();
      final method = (p['method'] ?? '').toString();
      final id = (p['id'] ?? '').toString();
      final customer = (p['customer'] ?? '').toString();
      final rawDate = p['rawDate'] is DateTime ? p['rawDate'] as DateTime : null;

      if (_statusFilter != 'সব') {
        final matchStatus = status == _statusFilter;
        final matchMethod = method.toLowerCase().contains(_statusFilter.toLowerCase());
        if (!matchStatus && !matchMethod) return false;
      }
      if (_customRange != null && rawDate != null) {
        final s = DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day);
        final e = DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day, 23, 59, 59, 999);
        if (rawDate.isBefore(s) || rawDate.isAfter(e)) return false;
      }
      if (q.isNotEmpty) {
        final hit = id.toLowerCase().contains(q) ||
            method.toLowerCase().contains(q) ||
            customer.toLowerCase().contains(q) ||
            status.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _exportSettlement(
    List<Map<String, dynamic>> rows,
    double gross,
    double comm,
    double net, {
    required bool isExcel,
  }) async {
    try {
      final tableRows = rows.map((p) {
        final amt = (p['amount'] as num?)?.toDouble() ?? 0;
        return [
          '${p['id'] ?? ''}',
          '${p['customer'] ?? p['method'] ?? ''}',
          '${p['method'] ?? ''}',
          '${p['date'] ?? ''}',
          '${p['status'] ?? ''}',
          PartnerFinanceService.formatTaka(amt),
        ];
      }).toList();

      const headers = ['আইডি', 'বিবরণ', 'মাধ্যম', 'তারিখ', 'স্ট্যাটাস', 'টাকা'];
      final totals = [
        'মোট বিক্রয়: ${PartnerFinanceService.formatTaka(gross)}',
        'কমিশন: -${PartnerFinanceService.formatTaka(comm)}',
        'প্রাপ্য: ${PartnerFinanceService.formatTaka(net)}',
      ];
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'অনলাইন হিসাব ও সেটেলমেন্ট',
          headers: headers,
          rows: tableRows,
          totals: totals,
          filePrefix: 'online-settlement',
        );
      } else {
        await ReportExport.sharePdf(
          title: 'অনলাইন হিসাব ও সেটেলমেন্ট',
          subtitle: 'মোট এন্ট্রি: ${PartnerFinanceService.toBn(rows.length)}টি',
          headers: headers,
          rows: tableRows,
          totals: totals,
          filePrefix: 'online-settlement',
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('রিপোর্ট তৈরি করা যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
  }

  Future<void> _requestPayout() async {
    final avail = PartnerFinanceService.priyodealSettlementNet;
    final entry = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => _OnlinePayoutWithdrawPage(availableBalance: avail),
      ),
    );
    if (entry == null || !mounted) return;
    setState(() {
      _payouts.insert(0, entry);
    });
    await _savePayouts();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${PartnerFinanceService.formatTaka((entry['amount'] as num).toDouble())} উইথড্র অনুরোধ পাঠানো হয়েছে (স্ট্যাটাস: পেন্ডিং)',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final gross = PartnerFinanceService.priyodealSettlementGross;
    final comm = PartnerFinanceService.priyodealSettlementCommission;
    final net = PartnerFinanceService.priyodealSettlementNet;
    final entries = _filteredEntries();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'অনলাইন হিসাব ও সেটেলমেন্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
            onPressed: () => _exportSettlement(entries, gross, comm, net, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
            onPressed: () => _exportSettlement(entries, gross, comm, net, isExcel: true),
          ),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF0057FF)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'অনলাইন সম্পন্ন বিক্রয় (কমিশন বাদে, API অনুযায়ী)',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  PartnerFinanceService.formatTaka(net),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'মোট বিক্রয়: ${PartnerFinanceService.formatTaka(gross)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                    Text(
                      'কমিশন: -${PartnerFinanceService.formatTaka(comm)}',
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _requestPayout,
                    icon: const Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 18,
                    ),
                    label: const Text(
                      'টাকা উত্তোলন করুন (Withdraw)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0A3D7A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── Search Bar + Filter + Date Range on One Clean Row ────────────
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'আইডি, মাধ্যম বা ক্রেতা খুঁজুন...',
                    hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 17),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderCol),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'স্ট্যাটাস / মাধ্যম ফিল্টার',
                onSelected: (v) => setState(() => _statusFilter = v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'সব', child: Text('সব সেটেলমেন্ট')),
                  PopupMenuItem(value: 'সম্পন্ন', child: Text('সম্পন্ন')),
                  PopupMenuItem(value: 'পেন্ডিং', child: Text('পেন্ডিং')),
                  PopupMenuItem(value: 'বিকাশ', child: Text('বিকাশ')),
                  PopupMenuItem(value: 'নগদ', child: Text('নগদ')),
                  PopupMenuItem(value: 'ব্যাংক', child: Text('ব্যাংক')),
                ],
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: _statusFilter == 'সব'
                        ? cardBg
                        : PartnerTheme.primaryBlue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _statusFilter == 'সব'
                          ? borderCol
                          : PartnerTheme.primaryBlue,
                    ),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 20,
                    color: _statusFilter == 'সব'
                        ? mutedCol
                        : PartnerTheme.primaryBlue,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _pickDateRange,
                onLongPress: _customRange != null
                    ? () => setState(() => _customRange = null)
                    : null,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: _customRange == null
                        ? cardBg
                        : PartnerTheme.primaryBlue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _customRange == null
                          ? borderCol
                          : PartnerTheme.primaryBlue,
                    ),
                  ),
                  child: Icon(
                    Icons.date_range_rounded,
                    size: 20,
                    color: _customRange == null
                        ? mutedCol
                        : PartnerTheme.primaryBlue,
                  ),
                ),
              ),
            ],
          ),
          if (_statusFilter != 'সব' || _customRange != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                if (_statusFilter != 'সব')
                  Chip(
                    label: Text(_statusFilter, style: const TextStyle(fontSize: 11)),
                    onDeleted: () => setState(() => _statusFilter = 'সব'),
                    visualDensity: VisualDensity.compact,
                  ),
                if (_customRange != null)
                  Chip(
                    label: Text(
                      '${PartnerFinanceService.formatBnDate(_customRange!.start)} - ${PartnerFinanceService.formatBnDate(_customRange!.end)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onDeleted: () => setState(() => _customRange = null),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'সেটেলমেন্ট হিস্ট্রি',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              Text(
                '${PartnerFinanceService.toBn(entries.length)}টি রেকর্ড',
                style: TextStyle(fontSize: 11.5, color: mutedCol, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Center(
                child: Text(
                  'কোনো সেটেলমেন্ট রেকর্ড পাওয়া যায়নি',
                  style: TextStyle(fontSize: 12.5, color: mutedCol),
                ),
              ),
            )
          else
            ...entries.map(
              (p) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: PartnerTheme.primaryEmerald.withValues(
                      alpha: 0.12,
                    ),
                    child: const Icon(
                      Icons.payments_outlined,
                      color: PartnerTheme.primaryEmerald,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    '${p['customer'] ?? p['method']}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'ID: ${p['id']} • ${p['method']} • ${p['date']}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        PartnerFinanceService.formatTaka(
                          (p['amount'] as num).toDouble(),
                        ),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${p['status']}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: p['status'] == 'সম্পন্ন'
                              ? PartnerTheme.primaryEmerald
                              : PartnerTheme.warningAmber,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 5. CUSTOMER REVIEWS & INQUIRIES (কাস্টমার রিভিউ ও চ্যাট)
// ─────────────────────────────────────────────────────────────────────────────
class OnlineReviewsScreen extends StatefulWidget {
  const OnlineReviewsScreen({super.key});

  @override
  State<OnlineReviewsScreen> createState() => _OnlineReviewsScreenState();
}

class _OnlineReviewsScreenState extends State<OnlineReviewsScreen> {
  final List<Map<String, dynamic>> _reviews = [];

  Future<void> _replyDialog(int index) async {
    final ctrl = TextEditingController(
      text: _reviews[index]['reply'] as String,
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          '${_reviews[index]['customer']}-কে উত্তর দিন',
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'আপনার উত্তর লিখুন...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('পাঠান'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      setState(() => _reviews[index]['reply'] = ctrl.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'কাস্টমার রিভিউ ও রেটিং',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PartnerTheme.warningAmber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: PartnerTheme.warningAmber.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '০ ★',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309),
                      ),
                    ),
                    Text(
                      'অনলাইন শপ রেটিং',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  '${PartnerFinanceService.toBn(_reviews.length)}টি রিভিউ',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ..._reviews.asMap().entries.map((entry) {
            final idx = entry.key;
            final r = entry.value;
            final reply = (r['reply'] as String);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${r['customer']}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '★' * (r['rating'] as int),
                        style: const TextStyle(
                          color: PartnerTheme.warningAmber,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${r['product']}',
                    style: TextStyle(fontSize: 11, color: mutedCol),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${r['comment']}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  if (reply.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'আপনার উত্তর: $reply',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _replyDialog(idx),
                      icon: const Icon(Icons.reply_rounded, size: 16),
                      label: Text(
                        reply.isEmpty ? 'উত্তর দিন' : 'উত্তর এডিট',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 6. ONLINE ANALYTICS & REPORT (অনলাইন রিপোর্ট ও চার্ট)
// ─────────────────────────────────────────────────────────────────────────────
class OnlineAnalyticsScreen extends StatefulWidget {
  const OnlineAnalyticsScreen({super.key});

  @override
  State<OnlineAnalyticsScreen> createState() => _OnlineAnalyticsScreenState();
}

class _OnlineAnalyticsScreenState extends State<OnlineAnalyticsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _periodMode = 'month'; // day, month, year, custom
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  String _statusFilter = 'সব';

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _bn2(int n) => PartnerFinanceService.toBn(n).padLeft(2, '০');

  String _fmtBnDayMonthYear(DateTime d) =>
      '${_bn2(d.day)} ${_bnMonths[d.month - 1]}, ${PartnerFinanceService.toBn(d.year % 100)}';

  String get _rangeHeaderText {
    switch (_periodMode) {
      case 'day':
        return _fmtBnDayMonthYear(_anchor);
      case 'month':
        final first = DateTime(_anchor.year, _anchor.month, 1);
        final last = DateTime(_anchor.year, _anchor.month + 1, 0);
        return '${_fmtBnDayMonthYear(first)} - ${_fmtBnDayMonthYear(last)}';
      case 'year':
        return 'জানুয়ারি - ডিসেম্বর, ${PartnerFinanceService.toBn(_anchor.year)}';
      case 'custom':
        if (_customRange == null) return 'কাস্টম তারিখ';
        return '${_fmtBnDayMonthYear(_customRange!.start)} - ${_fmtBnDayMonthYear(_customRange!.end)}';
      default:
        return 'সব সময়';
    }
  }

  void _stepAnchor(int dir) {
    setState(() {
      if (_periodMode == 'day') {
        _anchor = _anchor.add(Duration(days: dir));
      } else if (_periodMode == 'month') {
        _anchor = DateTime(_anchor.year, _anchor.month + dir, 1);
      } else if (_periodMode == 'year') {
        _anchor = DateTime(_anchor.year + dir, 1, 1);
      }
    });
  }

  ({DateTime? start, DateTime? end}) _resolveDateBounds() {
    switch (_periodMode) {
      case 'day':
        final s = DateTime(_anchor.year, _anchor.month, _anchor.day);
        return (start: s, end: DateTime(s.year, s.month, s.day, 23, 59, 59, 999));
      case 'month':
        final s = DateTime(_anchor.year, _anchor.month, 1);
        final last = DateTime(_anchor.year, _anchor.month + 1, 0);
        return (start: s, end: DateTime(last.year, last.month, last.day, 23, 59, 59, 999));
      case 'year':
        return (
          start: DateTime(_anchor.year, 1, 1),
          end: DateTime(_anchor.year, 12, 31, 23, 59, 59, 999),
        );
      case 'custom':
        if (_customRange != null) {
          final s = DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day);
          final e = DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day, 23, 59, 59, 999);
          return (start: s, end: e);
        }
        return (start: null, end: null);
      default:
        return (start: null, end: null);
    }
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      confirmText: 'প্রয়োগ করুন',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _periodMode = 'custom';
      });
    }
  }

  Future<void> _export(
    List<OnlineOrder> orders, {
    required bool isExcel,
  }) async {
    final rows = orders.map((o) => [
          o.orderId, o.customerName, o.customerPhone,
          o.items.join(', '), o.totalAmount.toStringAsFixed(2),
          o.isPrepaid ? 'প্রিপেইড' : 'ক্যাশ অন ডেলিভারি',
          o.rawStatus.isEmpty ? o.status.name : o.rawStatus,
        ]).toList();
    final total = orders.fold(0.0, (sum, o) => sum + o.totalAmount);
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'অনলাইন বিক্রয় রিপোর্ট ($_rangeHeaderText)',
          headers: const ['অর্ডার', 'ক্রেতা', 'ফোন', 'পণ্য', 'পরিমাণ (৳)', 'পেমেন্ট', 'স্ট্যাটাস'],
          rows: rows, totals: ['মোট: ${PartnerFinanceService.formatTaka(total)}'],
          filePrefix: 'priyodeal-online-report');
      } else {
        await ReportExport.sharePdf(
          title: 'অনলাইন বিক্রয় রিপোর্ট ($_rangeHeaderText)',
          headers: const ['অর্ডার', 'ক্রেতা', 'ফোন', 'পণ্য', 'পরিমাণ (৳)', 'পেমেন্ট', 'স্ট্যাটাস'],
          rows: rows, totals: ['মোট: ${PartnerFinanceService.formatTaka(total)}'],
          filePrefix: 'priyodeal-online-report');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('ফাইল তৈরি করা যায়নি: $e'),
        backgroundColor: PartnerTheme.dangerRose));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final bounds = _resolveDateBounds();
    final q = _searchQuery.trim().toLowerCase();
    final orders = PartnerFinanceService.onlineOrders.where((o) {
      final dt = o.date;
      if (dt != null) {
        if (bounds.start != null && dt.isBefore(bounds.start!)) return false;
        if (bounds.end != null && dt.isAfter(bounds.end!)) return false;
      }
      if (_statusFilter != 'সব') {
        final match = (_statusFilter == 'অর্ডার' && o.status == OrderStatus.pending) ||
            o.dispatchLabel == _statusFilter;
        if (!match) return false;
      }
      if (q.isNotEmpty) {
        final hit = o.orderId.toLowerCase().contains(q) ||
            o.customerName.toLowerCase().contains(q) ||
            o.customerPhone.toLowerCase().contains(q) ||
            o.items.any((it) => it.toLowerCase().contains(q));
        if (!hit) return false;
      }
      return true;
    }).toList();

    final prepaidTotal = orders
        .where((o) => o.isPrepaid)
        .fold(0.0, (s, o) => s + o.totalAmount);
    final codTotal = orders
        .where((o) => !o.isPrepaid)
        .fold(0.0, (s, o) => s + o.totalAmount);
    final completedTotal = orders
        .where((o) => o.status == OrderStatus.completed)
        .fold(0.0, (s, o) => s + o.totalAmount);
    final pendingTotal = orders
        .where((o) => o.status != OrderStatus.completed)
        .fold(0.0, (s, o) => s + o.totalAmount);

    final bars = [
      (
        label: 'মোট অর্ডার',
        val: prepaidTotal + codTotal,
        col: PartnerTheme.primaryBlue,
      ),
      (label: 'প্রিপেইড', val: prepaidTotal, col: PartnerTheme.primaryEmerald),
      (label: 'ক্যাশ অন', val: codTotal, col: PartnerTheme.warningAmber),
      (label: 'ডেলিভারড', val: completedTotal, col: PartnerTheme.primaryIndigo),
      (label: 'চলমান', val: pendingTotal, col: PartnerTheme.dangerRose),
    ];
    final maxV = bars.fold<double>(1.0, (m, e) => e.val > m ? e.val : m);
    final canStep =
        _periodMode == 'day' || _periodMode == 'month' || _periodMode == 'year';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'অনলাইন বিক্রয় রিপোর্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(
              Icons.picture_as_pdf_outlined,
              color: PartnerTheme.dangerRose,
            ),
            onPressed: () => _export(orders, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(
              Icons.table_chart_outlined,
              color: PartnerTheme.primaryEmerald,
            ),
            onPressed: () => _export(orders, isExcel: true),
          ),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          // ── TOP: Date Stepper + 4 Tabs (দিন | মাস | বছর | কাস্টম) ────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            decoration: BoxDecoration(
              color: PartnerTheme.primaryBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: canStep ? () => _stepAnchor(-1) : null,
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: canStep ? Colors.white : Colors.white30,
                    size: 24,
                  ),
                ),
                Expanded(
                  child: Text(
                    _rangeHeaderText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: canStep ? () => _stepAnchor(1) : null,
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: canStep ? Colors.white : Colors.white30,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (key, label) in const [
                ('day', 'দিন'),
                ('month', 'মাস'),
                ('year', 'বছর'),
                ('custom', 'কাস্টম'),
              ]) ...[
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (key == 'custom') {
                        _pickCustomDateRange();
                      } else {
                        setState(() {
                          _periodMode = key;
                          _anchor = DateTime.now();
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                      decoration: BoxDecoration(
                        color: _periodMode == key ? PartnerTheme.primaryBlue : cardBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _periodMode == key ? PartnerTheme.primaryBlue : borderCol,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (key == 'custom') ...[
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 12,
                              color: _periodMode == key ? Colors.white : PartnerTheme.primaryBlue,
                            ),
                            const SizedBox(width: 2),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _periodMode == key ? Colors.white : null,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (key != 'custom') const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // ── Search Bar + Status Filter ────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'অর্ডার আইডি, ক্রেতা বা পণ্য খুঁজুন...',
                    hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderCol),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'স্ট্যাটাস ফিল্টার',
                onSelected: (v) => setState(() => _statusFilter = v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'সব', child: Text('সব অর্ডার')),
                  PopupMenuItem(value: 'অর্ডার', child: Text('অর্ডার (নতুন)')),
                  PopupMenuItem(value: 'প্যাকড', child: Text('প্যাকড')),
                  PopupMenuItem(value: 'ডেলিভারির পথে', child: Text('ডেলিভারির পথে')),
                  PopupMenuItem(value: 'ডেলিভারড', child: Text('ডেলিভারড')),
                  PopupMenuItem(value: 'বাতিল', child: Text('বাতিল')),
                ],
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: _statusFilter == 'সব'
                        ? cardBg
                        : PartnerTheme.primaryBlue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _statusFilter == 'সব' ? borderCol : PartnerTheme.primaryBlue,
                    ),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 20,
                    color: _statusFilter == 'সব' ? mutedCol : PartnerTheme.primaryBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'অনলাইন অর্ডার বিশ্লেষণ চার্ট (${PartnerFinanceService.toBn(orders.length)}টি অর্ডার)',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 165,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: bars.map((b) {
                      final ratio = (b.val / maxV).clamp(0.08, 1.0);
                      return Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              PartnerFinanceService.formatTaka(b.val),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: b.col,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 108 * ratio,
                              width: 28,
                              decoration: BoxDecoration(
                                color: b.col,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(8),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              b.label,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: mutedCol,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'অর্ডার তালিকা',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (orders.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Center(
                child: Text(
                  'এই সময়কালে কোনো অনলাইন অর্ডার পাওয়া যায়নি',
                  style: TextStyle(fontSize: 12.5, color: mutedCol),
                ),
              ),
            )
          else
            ...orders.map((o) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${o.customerName} (#${o.orderId})',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${o.items.join(', ')}${o.date != null ? ' • ${PartnerFinanceService.formatBnDate(o.date!)}' : ''}',
                      style: const TextStyle(fontSize: 11),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          PartnerFinanceService.formatTaka(o.totalAmount),
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          o.dispatchLabel,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}

/// Dedicated Full-Page Online Payout / Withdraw Request Screen.
/// Supports selecting bKash Merchant, Nagad Merchant, or Bank Account,
/// entering the respective account/merchant number & amount, and returns
/// a persistent Pending withdrawal record for the Payout History list.
class _OnlinePayoutWithdrawPage extends StatefulWidget {
  final double availableBalance;

  const _OnlinePayoutWithdrawPage({required this.availableBalance});

  @override
  State<_OnlinePayoutWithdrawPage> createState() =>
      _OnlinePayoutWithdrawPageState();
}

class _OnlinePayoutWithdrawPageState extends State<_OnlinePayoutWithdrawPage> {
  String _method = 'বিকাশ মার্চেন্ট';
  final TextEditingController _numberCtrl = TextEditingController();
  final TextEditingController _bankNameCtrl = TextEditingController();
  final TextEditingController _holderCtrl = TextEditingController();
  late final TextEditingController _amtCtrl;
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _amtCtrl = TextEditingController(
      text: widget.availableBalance > 0
          ? widget.availableBalance.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _bankNameCtrl.dispose();
    _holderCtrl.dispose();
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amtCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final accNum = _numberCtrl.text.trim();
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সঠিক টাকার পরিমাণ লিখুন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    if (accNum.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _method == 'ব্যাংক অ্যাকাউন্ট'
                ? 'ব্যাংক অ্যাকাউন্ট নাম্বার লিখুন'
                : '$_method নাম্বার লিখুন',
          ),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    if (_method != 'ব্যাংক অ্যাকাউন্ট') {
      final mobileErr = validateMobileBankingNumber(accNum);
      if (mobileErr != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(mobileErr),
            backgroundColor: PartnerTheme.dangerRose,
          ),
        );
        return;
      }
    }
    final verified = await verifyWithdrawalPassword(context);
    if (!verified || !mounted) return;
    final now = DateTime.now();
    final id = 'PAY-${now.millisecondsSinceEpoch.toString().substring(7)}';
    final bankInfo = (_method == 'ব্যাংক অ্যাকাউন্ট' &&
            _bankNameCtrl.text.trim().isNotEmpty)
        ? '${_bankNameCtrl.text.trim()} • '
        : '';
    final entry = <String, dynamic>{
      'id': id,
      'method': _method,
      'accountNumber': accNum,
      'bankName': _bankNameCtrl.text.trim(),
      'holderName': _holderCtrl.text.trim(),
      'customer': '$bankInfo$accNum',
      'note': _noteCtrl.text.trim(),
      'date': PartnerFinanceService.formatBnDateTime(now),
      'rawDate': now,
      'rawDateIso': now.toIso8601String(),
      'amount': amt,
      'status': 'পেন্ডিং',
    };
    Navigator.pop(context, entry);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final isBank = _method == 'ব্যাংক অ্যাকাউন্ট';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'টাকা উত্তোলন (উইথড্র)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A3D7A), Color(0xFF0057FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'উত্তোলনযোগ্য অনলাইন ব্যালেন্স',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    PartnerFinanceService.formatTaka(widget.availableBalance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'গ্রহণের মাধ্যম নির্বাচন করুন',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (label, icon) in const [
                  ('বিকাশ মার্চেন্ট', Icons.phone_android_rounded),
                  ('নগদ মার্চেন্ট', Icons.account_balance_wallet_outlined),
                  ('ব্যাংক অ্যাকাউন্ট', Icons.account_balance_outlined),
                ]) ...[
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _method = label),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 6),
                        decoration: BoxDecoration(
                          color: _method == label
                              ? PartnerTheme.primaryBlue
                              : cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _method == label
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              icon,
                              size: 18,
                              color: _method == label
                                  ? Colors.white
                                  : PartnerTheme.primaryBlue,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: _method == label ? Colors.white : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (label != 'ব্যাংক অ্যাকাউন্ট') const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 16),

            if (isBank) ...[
              TextField(
                controller: _bankNameCtrl,
                decoration: InputDecoration(
                  labelText: 'ব্যাংকের নাম (যেমন: ডাচ-বাংলা, ইসলামী ব্যাংক)',
                  prefixIcon: const Icon(Icons.account_balance_outlined, size: 19),
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _holderCtrl,
                decoration: InputDecoration(
                  labelText: 'অ্যাকাউন্ট হোল্ডারের নাম',
                  prefixIcon: const Icon(Icons.person_outline_rounded, size: 19),
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            TextField(
              controller: _numberCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: isBank
                    ? 'ব্যাংক অ্যাকাউন্ট নাম্বার'
                    : '$_method নাম্বার',
                hintText: isBank ? 'অ্যাকাউন্ট নাম্বার লিখুন' : '01XXXXXXXXX',
                prefixIcon: Icon(
                  isBank ? Icons.numbers_rounded : Icons.phone_android_rounded,
                  size: 19,
                ),
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                labelText: 'উত্তোলনের পরিমাণ (৳)',
                prefixText: '৳ ',
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'নোট (ঐচ্ছিক)',
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryEmerald,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text(
                  'উইথড্র অনুরোধ পাঠান',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
