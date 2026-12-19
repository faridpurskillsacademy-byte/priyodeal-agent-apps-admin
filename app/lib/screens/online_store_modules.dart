import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_service.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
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
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
                          fontWeight: FontWeight.w800,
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
                              fontWeight: FontWeight.w800,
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
                return Container(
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
                                fontWeight: FontWeight.w800,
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
                              fontWeight: FontWeight.w800,
                              color: isOnline
                                  ? PartnerTheme.primaryEmerald
                                  : mutedCol,
                            ),
                          ),
                        ],
                      ),
                    ],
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
          style: TextStyle(fontWeight: FontWeight.w800),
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
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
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
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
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
                          fontWeight: FontWeight.w800,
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
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
                          fontWeight: FontWeight.w900,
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
                              fontWeight: FontWeight.w900,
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
          style: TextStyle(fontWeight: FontWeight.w800),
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
  List<Map<String, dynamic>> _payouts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {}

  Future<void> _requestPayout() async {
    final avail = PartnerFinanceService.priyodealSettlementNet;
    final amtCtrl = TextEditingController(text: avail.toStringAsFixed(0));
    String method = 'বিকাশ মার্চেন্ট';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'টাকা উত্তোলন অনুরোধ (Payout)',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(
                  labelText: 'গ্রহণের মাধ্যম',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'বিকাশ মার্চেন্ট',
                    child: Text('বিকাশ মার্চেন্ট'),
                  ),
                  DropdownMenuItem(
                    value: 'নগদ মার্চেন্ট',
                    child: Text('নগদ মার্চেন্ট'),
                  ),
                  DropdownMenuItem(
                    value: 'ব্যাংক অ্যাকাউন্ট',
                    child: Text('ব্যাংক অ্যাকাউন্ট'),
                  ),
                ],
                onChanged: (v) => setDState(() => method = v ?? method),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'উত্তোলনের পরিমাণ (৳)',
                  prefixText: '৳ ',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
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
                if ((double.tryParse(amtCtrl.text.trim()) ?? 0) <= 0) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('অনুরোধ পাঠান'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      ApiService.showNotice(ApiPendingException().message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gross = PartnerFinanceService.priyodealSettlementGross;
    final comm = PartnerFinanceService.priyodealSettlementCommission;
    final net = PartnerFinanceService.priyodealSettlementNet;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'অনলাইন হিসাব (সেটেলমেন্ট API pending)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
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
                    fontWeight: FontWeight.w900,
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
                      style: TextStyle(fontWeight: FontWeight.w800),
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
          const SizedBox(height: 16),
          const Text(
            'সেটেলমেন্ট হিস্ট্রি',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ..._payouts.map(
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
                  '${p['method']}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  '${p['id']} • ${p['date']}',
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
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${p['status']}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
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
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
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
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
                        fontWeight: FontWeight.w900,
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
                    fontWeight: FontWeight.w800,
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
                          fontWeight: FontWeight.w800,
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
                          fontWeight: FontWeight.w800,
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
class OnlineAnalyticsScreen extends StatelessWidget {
  const OnlineAnalyticsScreen({super.key});

  Future<void> _export(BuildContext context, {required bool isExcel}) async {
    final orders = PartnerFinanceService.onlineOrders;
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
          title: 'অনলাইন বিক্রয় রিপোর্ট',
          headers: const ['অর্ডার', 'ক্রেতা', 'ফোন', 'পণ্য', 'পরিমাণ (৳)', 'পেমেন্ট', 'স্ট্যাটাস'],
          rows: rows, totals: ['মোট: ${PartnerFinanceService.formatTaka(total)}'],
          filePrefix: 'priyodeal-online-report');
      } else {
        await ReportExport.sharePdf(
          title: 'অনলাইন বিক্রয় রিপোর্ট',
          headers: const ['অর্ডার', 'ক্রেতা', 'ফোন', 'পণ্য', 'পরিমাণ (৳)', 'পেমেন্ট', 'স্ট্যাটাস'],
          rows: rows, totals: ['মোট: ${PartnerFinanceService.formatTaka(total)}'],
          filePrefix: 'priyodeal-online-report');
      }
    } catch (e) {
      if (!context.mounted) return;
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

    final orders = PartnerFinanceService.onlineOrders;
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

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'অনলাইন বিক্রয় রিপোর্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(
              Icons.picture_as_pdf_outlined,
              color: PartnerTheme.dangerRose,
            ),
            onPressed: () => _export(context, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(
              Icons.table_chart_outlined,
              color: PartnerTheme.primaryEmerald,
            ),
            onPressed: () => _export(context, isExcel: true),
          ),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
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
                const Text(
                  'অনলাইন অর্ডার বিশ্লেষণ চার্ট',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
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
                                fontWeight: FontWeight.w800,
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
        ],
      ),
    );
  }
}
