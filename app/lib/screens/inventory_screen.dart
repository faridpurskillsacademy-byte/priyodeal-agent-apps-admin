import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';
import '../widgets/size_stock.dart';
import 'add_supplier_product_screen.dart';
import 'barcode_scanner_screen.dart';

class BusinessInventoryScreen extends StatefulWidget {
  final VoidCallback? onOpenWholesale;

  const BusinessInventoryScreen({super.key, this.onOpenWholesale});

  @override
  State<BusinessInventoryScreen> createState() =>
      _BusinessInventoryScreenState();
}

class _BusinessInventoryScreenState extends State<BusinessInventoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'সব';
  String _filter = 'all'; // all, low, ok
  int _topSummaryTab = 0; // 0 = টোটাল পণ্য, 1 = মোট পণ্যের মূল্য

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showEditProductPopup(BusinessProduct p) {
    final buyCtrl = TextEditingController(text: p.buyPrice.toStringAsFixed(0));
    final sellCtrl = TextEditingController(
      text: p.sellPrice.toStringAsFixed(0),
    );
    final stockCtrl = TextEditingController(text: p.stock.toStringAsFixed(0));
    final features = AuthService.cachedAccount?.features ?? const <String>{};
    bool has(List<String> keys) =>
        features.isEmpty || keys.any(features.contains);
    final expiryCtrl = TextEditingController(text: p.expiryDate);
    final batchCtrl = TextEditingController(text: p.batchNo);
    final sizeCtrl = TextEditingController(text: p.size);
    // Garments size-wise quantities, prefilled from the product.
    final sizeStockCtrls = sizeStockControllers(p.sizeStock);
    final showSizeStock = has(['size']) || p.sizeStock.isNotEmpty;
    final colorCtrl = TextEditingController(text: p.color);
    final brandCtrl = TextEditingController(text: p.brand);
    final shadeCtrl = TextEditingController(text: p.shade);
    final weightCtrl = TextEditingController(text: p.weight);
    Widget extraField(TextEditingController c, String label) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final buyVal = double.tryParse(buyCtrl.text.trim()) ?? 0;
          final sellVal = double.tryParse(sellCtrl.text.trim()) ?? 0;
          final profit = sellVal - buyVal;
          final imgPath = (p.imageAsset != null && p.imageAsset!.isNotEmpty)
              ? p.imageAsset!
              : PartnerFinanceService.defaultImageForProduct(
                  p.name,
                  p.category,
                );

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            titlePadding: const EdgeInsets.fromLTRB(18, 16, 14, 8),
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ProductImageThumb(
                    imagePath: imgPath,
                    width: 38,
                    height: 38,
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
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${p.category} • ${p.unit}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: buyCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlgState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'ক্রয়মূল্য (৳)',
                      prefixText: '৳ ',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: sellCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlgState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'বিক্রয়মূল্য (৳)',
                      prefixText: '৳ ',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stockCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'স্টক (${p.unit})',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (has(['brand'])) extraField(brandCtrl, 'ব্র্যান্ড'),
                  if (has(['expiry', 'expiry_date']))
                    extraField(expiryCtrl, 'মেয়াদ শেষের তারিখ (YYYY-MM-DD)'),
                  if (has(['batch', 'batch_no']))
                    extraField(batchCtrl, 'ব্যাচ নম্বর'),
                  if (showSizeStock) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SizeStockFields(
                        controllers: sizeStockCtrls,
                        onChanged: () {
                          // Stock field shows the auto total.
                          final total = sizeStockFromControllers(sizeStockCtrls)
                              .values
                              .fold(0.0, (sum, v) => sum + v);
                          setDlgState(() {
                            if (total > 0 || p.sizeStock.isNotEmpty) {
                              stockCtrl.text = total.toStringAsFixed(0);
                            }
                          });
                        },
                      ),
                    ),
                    extraField(sizeCtrl, 'সাইজ'),
                  ],
                  if (has(['color'])) extraField(colorCtrl, 'রঙ'),
                  if (has(['shade'])) extraField(shadeCtrl, 'শেড'),
                  if (has(['weight'])) extraField(weightCtrl, 'ওজন'),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (profit >= 0
                                  ? PartnerTheme.primaryEmerald
                                  : PartnerTheme.dangerRose)
                              .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'প্রতি ${p.unit}-এ লাভ: ${PartnerFinanceService.formatTaka(profit)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: profit >= 0
                            ? PartnerTheme.primaryEmerald
                            : PartnerTheme.dangerRose,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('বাতিল'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final b = double.tryParse(buyCtrl.text.trim());
                  final s = double.tryParse(sellCtrl.text.trim());
                  var st = double.tryParse(stockCtrl.text.trim());
                  if (b == null || s == null || s <= 0) return;
                  // Garments: send size-wise quantities; total = sum.
                  // All-zero sizes on a product that never had size
                  // stock must not wipe the manual stock.
                  final sizeStock = showSizeStock
                      ? sizeStockFromControllers(sizeStockCtrls)
                      : const <String, double>{};
                  final sizeTotal = sizeStock.values.fold(
                    0.0,
                    (sum, v) => sum + v,
                  );
                  final sendSizeStock = sizeTotal > 0 || p.sizeStock.isNotEmpty;
                  if (sendSizeStock) st = sizeTotal;
                  final ok = await PartnerFinanceService.updateProduct(
                    p,
                    buyPrice: b,
                    sellPrice: s,
                    stock: st,
                    extra: {
                      'expiry_date': expiryCtrl.text.trim(),
                      'batch_no': batchCtrl.text.trim(),
                      'size': sizeCtrl.text.trim(),
                      if (sendSizeStock) 'size_stock': sizeStock,
                      'color': colorCtrl.text.trim(),
                      'brand': brandCtrl.text.trim(),
                      'shade': shadeCtrl.text.trim(),
                      'weight': weightCtrl.text.trim(),
                    },
                  );
                  if (!ok) return;
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${p.name} আপডেট হয়েছে!')),
                    );
                  }
                },
                child: const Text('আপডেট ✓'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openAddProductPage() async {
    final entry = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => const AddSupplierProductScreen(
          title: 'নতুন পণ্য যোগ করুন',
          buttonLabel: 'পণ্য সংরক্ষণ করুন ✓',
        ),
      ),
    );
    if (entry == null) return;
    final ok = await PartnerFinanceService.addQuickProduct(
      name: (entry['name'] ?? '').toString(),
      unit: (entry['unit'] ?? 'পিস').toString(),
      buyPrice: (entry['buyPrice'] as num?)?.toDouble() ?? 0,
      sellPrice: (entry['sellPrice'] as num?)?.toDouble() ?? 0,
      stock: (entry['qty'] as num?)?.toDouble() ?? 0,
      category: (entry['category'] ?? 'নিত্যপণ্য').toString(),
      sku: entry['sku']?.toString(),
      imageAsset: entry['imageAsset']?.toString(),
      extra: (entry['extra'] as Map?)?.cast<String, dynamic>(),
      minAlertStock: (entry['minAlertStock'] as num?)?.round(),
    );
    if (mounted && ok) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${entry['name']} স্টকে যুক্ত হয়েছে!'),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
    }
  }

  Future<void> _openTransferPage() async {
    if (PartnerFinanceService.products.isEmpty) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const StockTransferScreen()),
    );
    if (done == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final cats = [
      'সব',
      ...{
        ...PartnerFinanceService.categories,
        ...PartnerFinanceService.products.map((p) => p.category),
      },
    ];
    if (!cats.contains(_selectedCategory)) _selectedCategory = 'সব';

    final qLow = _searchQuery.toLowerCase();
    final filtered = PartnerFinanceService.products.where((p) {
      final matchesCat =
          _selectedCategory == 'সব' || p.category == _selectedCategory;
      final matchesText =
          _searchQuery.isEmpty ||
          p.name.toLowerCase().contains(qLow) ||
          p.category.toLowerCase().contains(qLow) ||
          p.sku.toLowerCase().contains(qLow);
      if (!matchesCat || !matchesText) return false;
      if (_filter == 'low') return p.isLowStock;
      if (_filter == 'ok') return !p.isLowStock;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'পণ্য ও স্টক',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_horiz_rounded),
            tooltip: 'শাখা ট্রান্সফার',
            onPressed: _openTransferPage,
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner_rounded),
            tooltip: 'বারকোড ও স্টিকার',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Column(
              children: [
                // 1. Clean Top 2 Interactive Summary Tabs
                Row(
                  children: [
                    for (final t in [
                      (
                        idx: 0,
                        title: 'টোটাল পণ্য',
                        mainVal:
                            '${PartnerFinanceService.toBn(PartnerFinanceService.products.length)}টি',
                        subVal:
                            '${PartnerFinanceService.toBn(PartnerFinanceService.totalStockUnits)} একক',
                        accent: PartnerTheme.primaryBlue,
                      ),
                      (
                        idx: 1,
                        title: 'মোট পণ্যের মূল্য',
                        mainVal: PartnerFinanceService.formatTaka(
                          PartnerFinanceService.totalStockValue,
                        ),
                        subVal:
                            'বিক্রয়: ${PartnerFinanceService.formatTaka(PartnerFinanceService.totalStockSellValue)}',
                        accent: PartnerTheme.primaryIndigo,
                      ),
                    ]) ...[
                      if (t.idx == 1) const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _topSummaryTab = t.idx),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: _topSummaryTab == t.idx
                                  ? t.accent
                                  : t.accent.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _topSummaryTab == t.idx
                                    ? t.accent
                                    : t.accent.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.title,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: _topSummaryTab == t.idx
                                        ? Colors.white70
                                        : mutedCol,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  t.mainVal,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    color: _topSummaryTab == t.idx
                                        ? Colors.white
                                        : t.accent,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  t.subVal,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: _topSummaryTab == t.idx
                                        ? Colors.white70
                                        : mutedCol,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),

                // 2. Search + Category Dropdown Row (Clean, minimal clutter)
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'পণ্য খুঁজুন...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 18,
                          ),
                          filled: true,
                          fillColor: cardBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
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
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('inv_cat_$_selectedCategory'),
                        initialValue: _selectedCategory,
                        isExpanded: true,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: cardBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                        items: cats
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(
                                  c,
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _selectedCategory = v ?? 'সব'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 3. Compact Filter Row or Profit Strip
                if (_topSummaryTab == 0)
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('সব', style: TextStyle(fontSize: 11)),
                        selected: _filter == 'all',
                        onSelected: (_) => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text(
                          'কম স্টক',
                          style: TextStyle(fontSize: 11),
                        ),
                        selected: _filter == 'low',
                        onSelected: (_) => setState(() => _filter = 'low'),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text(
                          'স্টকে আছে',
                          style: TextStyle(fontSize: 11),
                        ),
                        selected: _filter == 'ok',
                        onSelected: (_) => setState(() => _filter = 'ok'),
                      ),
                    ],
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryEmerald.withValues(
                        alpha: 0.08,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PartnerTheme.primaryEmerald.withValues(
                          alpha: 0.25,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'ক্রয়: ${PartnerFinanceService.formatTaka(PartnerFinanceService.totalStockValue)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'সম্ভাব্য লাভ: ${PartnerFinanceService.formatTaka(PartnerFinanceService.totalStockSellValue - PartnerFinanceService.totalStockValue)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: PartnerTheme.primaryEmerald,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // 4. Clean Minimalist Product List
          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 84),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final p = filtered[index];
                final imgPath =
                    (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                    ? p.imageAsset!
                    : PartnerFinanceService.defaultImageForProduct(
                        p.name,
                        p.category,
                      );
                return InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _showEditProductPopup(p),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.14 : 0.03,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFF6F9FC),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ProductImageThumb(
                            imagePath: imgPath,
                            fit: BoxFit.contain,
                            fallback: const Icon(
                              Icons.inventory_2_outlined,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.primaryBlue.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  p.category,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'ক্রয় ${PartnerFinanceService.formatTaka(p.buyPrice)} • বিক্রয় ${PartnerFinanceService.formatTaka(p.sellPrice)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: mutedCol,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (p.sizeStock.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  formatSizeStock(p),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (p.isLowStock
                                            ? PartnerTheme.dangerRose
                                            : PartnerTheme.primaryEmerald)
                                        .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      (p.isLowStock
                                              ? PartnerTheme.dangerRose
                                              : PartnerTheme.primaryEmerald)
                                          .withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                'স্টক: ${PartnerFinanceService.toBn(p.stock)} ${p.unit}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: p.isLowStock
                                      ? PartnerTheme.dangerRose
                                      : PartnerTheme.primaryEmerald,
                                ),
                              ),
                            ),
                            if (_topSummaryTab == 1) ...[
                              const SizedBox(height: 3),
                              Text(
                                PartnerFinanceService.formatTaka(
                                  p.stock * p.buyPrice,
                                ),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: PartnerTheme.primaryIndigo,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () async {
                                    // Size-wise stock: edit per size,
                                    // never adjust the total directly.
                                    if (p.sizeStock.isNotEmpty) {
                                      _showEditProductPopup(p);
                                      return;
                                    }
                                    try {
                                      await PartnerFinanceService.updateProduct(
                                        p,
                                        buyPrice: p.buyPrice,
                                        sellPrice: p.sellPrice,
                                        stock: (p.stock - 1).clamp(0, 999999),
                                      );
                                    } catch (e) {
                                      ApiService.showNotice(e.toString());
                                    }
                                    if (mounted) setState(() {});
                                  },
                                  child: const Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 22,
                                    color: PartnerTheme.dangerRose,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () async {
                                    // Size-wise stock: edit per size,
                                    // never adjust the total directly.
                                    if (p.sizeStock.isNotEmpty) {
                                      _showEditProductPopup(p);
                                      return;
                                    }
                                    try {
                                      await PartnerFinanceService.updateProduct(
                                        p,
                                        buyPrice: p.buyPrice,
                                        sellPrice: p.sellPrice,
                                        stock: p.stock + 5,
                                      );
                                    } catch (e) {
                                      ApiService.showNotice(e.toString());
                                    }
                                    if (mounted) setState(() {});
                                  },
                                  child: const Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 22,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
                                ),
                              ],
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
        onPressed: _openAddProductPage,
        backgroundColor: PartnerTheme.primaryIndigo,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'নতুন পণ্য',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-Screen Branch / Warehouse Stock Transfer Page
// ─────────────────────────────────────────────────────────────────────────────
class StockTransferScreen extends StatefulWidget {
  const StockTransferScreen({super.key});

  @override
  State<StockTransferScreen> createState() => _StockTransferScreenState();
}

class _StockTransferScreenState extends State<StockTransferScreen> {
  final _formKey = GlobalKey<FormState>();
  late String _productId;
  bool _mainToBranch2 = true;
  final _qtyCtrl = TextEditingController(text: '5');
  final _costCtrl = TextEditingController(text: '0');
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _productId = PartnerFinanceService.products.isNotEmpty
        ? PartnerFinanceService.products.first.id
        : '';
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (qty <= 0 || _productId.isEmpty) return;

    setState(() => _saving = true);
    await PartnerFinanceService.transferStockBetweenBranches(
      productId: _productId,
      qty: qty,
      fromMainToBranch2: _mainToBranch2,
      transferCost: double.tryParse(_costCtrl.text.trim()) ?? 0,
    );
    if (!mounted) return;
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final surfaceBg = isDark
        ? const Color(0xFF0D1526)
        : const Color(0xFFF8FAFC);

    final prods = PartnerFinanceService.products;

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        title: const Text(
          'পণ্য ট্রান্সফার',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Visual Route Cards
              Row(
                children: [
                  Icon(Icons.route_rounded, size: 15, color: mutedCol),
                  const SizedBox(width: 6),
                  Text(
                    'শাখা নির্বাচন',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: mutedCol,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _routeCard(
                      label: 'মিরপুর → উত্তরা',
                      active: _mainToBranch2,
                      cardBg: cardBg,
                      borderCol: borderCol,
                      onTap: () => setState(() => _mainToBranch2 = true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _routeCard(
                      label: 'উত্তরা → মিরপুর',
                      active: !_mainToBranch2,
                      cardBg: cardBg,
                      borderCol: borderCol,
                      onTap: () => setState(() => _mainToBranch2 = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 2. Product Dropdown Card
              Row(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 15, color: mutedCol),
                  const SizedBox(width: 6),
                  Text(
                    'পণ্য নির্বাচন',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: mutedCol,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: DropdownButtonFormField<String>(
                  initialValue: _productId.isEmpty ? null : _productId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'পণ্য বাছুন',
                    prefixIcon: Icon(Icons.inventory_2_outlined, size: 18),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  items: prods
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(
                            '${p.name} (${PartnerFinanceService.toBn(p.stock)} ${p.unit})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _productId = v);
                  },
                ),
              ),
              const SizedBox(height: 16),

              // 3. Quantity & Transfer Cost Card
              Row(
                children: [
                  Icon(Icons.straighten_rounded, size: 15, color: mutedCol),
                  const SizedBox(width: 6),
                  Text(
                    'পরিমাণ ও খরচ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: mutedCol,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'পরিমাণ *',
                          prefixIcon: Icon(Icons.numbers_rounded, size: 18),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                        ),
                        validator: (v) {
                          final d = double.tryParse(v?.trim() ?? '');
                          return (d == null || d <= 0) ? 'পরিমাণ দিন' : null;
                        },
                      ),
                    ),
                    Container(width: 1, height: 48, color: borderCol),
                    Expanded(
                      child: TextFormField(
                        controller: _costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'খরচ (৳)',
                          prefixText: '৳ ',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // 4. Submit Button
              ElevatedButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                label: const Text(
                  'ট্রান্সফার নিশ্চিত করুন',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryBlue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _routeCard({
    required String label,
    required bool active,
    required Color cardBg,
    required Color borderCol,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: active
              ? PartnerTheme.primaryBlue.withValues(alpha: 0.1)
              : cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? PartnerTheme.primaryBlue : borderCol,
            width: active ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.storefront_rounded,
              size: 16,
              color: active ? PartnerTheme.primaryBlue : Colors.grey,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: active ? PartnerTheme.primaryBlue : Colors.grey,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
