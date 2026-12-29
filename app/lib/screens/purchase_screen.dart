import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'purchase_expense_history_screen.dart';
import 'dena_pawna_screen.dart';
import 'supplier_catalog_screen.dart';
import '../widgets/account_picker_sheet.dart';

class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({super.key});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  int _step = 0; // 0 = সাপ্লায়ার তালিকা, 1 = ক্রয় চেকআউট
  String _supplierQuery = '';
  final TextEditingController _suppSearchCtrl = TextEditingController();

  String _selectedSupplierId = '';
  bool _manualMode = false; // false = সাপ্লায়ার ক্যাটালগ / পিক, true = ম্যানুয়াল নিজের মতো লেখা
  String _accountType = 'cash';
  bool _savingPurchase = false;
  PaymentAccount? _selectedAccount;
  String _payMode = 'paid'; // paid, partial, due

  Map<String, Map<String, dynamic>> _catalogCart = {};
  final List<Map<String, dynamic>> _manualItems = [];

  final TextEditingController _manualItemNameCtrl = TextEditingController();
  final TextEditingController _manualItemQtyCtrl = TextEditingController(
    text: '1',
  );
  final TextEditingController _manualItemPriceCtrl = TextEditingController();
  final TextEditingController _manualItemSellCtrl = TextEditingController();
  String _manualItemUnit = 'পিস';
  final TextEditingController _manualSummaryCtrl = TextEditingController();
  final TextEditingController _totalCtrl = TextEditingController(text: '0');
  final TextEditingController _paidCtrl = TextEditingController(text: '0');
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final supps = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .toList();
    if (supps.isNotEmpty) _selectedSupplierId = supps.first.id;
  }

  @override
  void dispose() {
    _suppSearchCtrl.dispose();
    _manualItemNameCtrl.dispose();
    _manualItemQtyCtrl.dispose();
    _manualItemPriceCtrl.dispose();
    _manualItemSellCtrl.dispose();
    _manualSummaryCtrl.dispose();
    _totalCtrl.dispose();
    _paidCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  bool _supplierHasAppCatalog(BusinessParty? supplier) {
    if (supplier == null) return false;
    // Registered marketplace / wholesale dealers carry product catalog
    return supplier.id == 'supp_1' ||
        supplier.name.contains('ডিলার') ||
        supplier.name.contains('হোলসেল') ||
        supplier.name.contains('ট্রেডার্স');
  }

  double get _computedTotal {
    if (_manualMode) {
      if (_manualItems.isNotEmpty) {
        return _manualItems.fold(
          0.0,
          (s, it) => s + ((it['qty'] as double) * (it['buyPrice'] as double)),
        );
      }
      return double.tryParse(_totalCtrl.text.trim()) ?? 0.0;
    }
    return _catalogCart.values.fold(
      0.0,
      (s, it) =>
          s +
          (((it['qty'] as num?)?.toDouble() ?? 0) *
              ((it['buyPrice'] as num?)?.toDouble() ?? 0)),
    );
  }

  void _syncTotals({bool fromManualOverride = false}) {
    if (!fromManualOverride &&
        (_catalogCart.isNotEmpty || (_manualMode && _manualItems.isNotEmpty))) {
      _totalCtrl.text = _computedTotal.toStringAsFixed(0);
    }
    final tot = double.tryParse(_totalCtrl.text.trim()) ?? _computedTotal;
    if (_payMode == 'paid') {
      _paidCtrl.text = tot.toStringAsFixed(0);
    } else if (_payMode == 'due') {
      _paidCtrl.text = '0';
    }
  }

  Future<void> _selectSupplierAndBrowseCatalog(BusinessParty supplier) async {
    setState(() {
      _selectedSupplierId = supplier.id;
      _manualMode = false;
    });
    final result = await Navigator.push<Map<String, Map<String, dynamic>>>(
      context,
      MaterialPageRoute(
        builder: (_) => SupplierCatalogScreen(
          supplier: supplier,
          initialCart: _catalogCart,
        ),
      ),
    );
    if (!mounted) return;
    if (result != null) {
      setState(() {
        _catalogCart = result;
        _manualMode = false;
        _step = 1;
        _syncTotals();
      });
    }
  }

  Future<void> _openSupplierCatalog(BusinessParty? supplier) async {
    final result = await Navigator.push<Map<String, Map<String, dynamic>>>(
      context,
      MaterialPageRoute(
        builder: (_) => SupplierCatalogScreen(
          supplier: supplier,
          initialCart: _catalogCart,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _catalogCart = result;
        _manualMode = false;
        _syncTotals();
      });
    }
  }

  void _addManualItemLine() {
    final name = _manualItemNameCtrl.text.trim();
    final qty = double.tryParse(_manualItemQtyCtrl.text.trim()) ?? 1;
    final rate = double.tryParse(_manualItemPriceCtrl.text.trim()) ?? 0;
    final sellRate = double.tryParse(_manualItemSellCtrl.text.trim()) ?? 0;
    if (name.isEmpty || rate <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('পণ্যের নাম ও প্রতি একক ক্রয় দর লিখুন!')),
      );
      return;
    }
    setState(() {
      _manualItems.add({
        'name': name,
        'qty': qty,
        'buyPrice': rate,
        if (sellRate > 0) 'sellPrice': sellRate,
        'unit': _manualItemUnit,
        'category': 'নিত্যপণ্য',
      });
      _manualItemNameCtrl.clear();
      _manualItemQtyCtrl.text = '1';
      _manualItemPriceCtrl.clear();
      _manualItemSellCtrl.clear();
      _syncTotals();
    });
  }

  Future<void> _addQuickSupplier() async {
    final beforeIds = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .map((p) => p.id)
        .toSet();
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AddMemberScreen(initialType: 'supplier'),
      ),
    );
    if (saved != true || !mounted) return;
    final latest = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .toList();
    if (latest.isNotEmpty) {
      final added =
          latest.where((p) => !beforeIds.contains(p.id)).firstOrNull ??
          latest.first;
      setState(() {
        _selectedSupplierId = added.id;
        _manualMode = !_supplierHasAppCatalog(added);
      });
    }
  }

  Future<void> _savePurchase() async {
    if (_savingPurchase) return;
    // Auto-capture typed manual product even if user didn't tap "+ যোগ" first
    if (_manualMode && _manualItemNameCtrl.text.trim().isNotEmpty) {
      final q = (double.tryParse(_manualItemQtyCtrl.text.trim()) ?? 1).clamp(
        0.1,
        99999.0,
      );
      final typedRate = double.tryParse(_manualItemPriceCtrl.text.trim()) ?? 0;
      final typedTotal = double.tryParse(_totalCtrl.text.trim()) ?? 0;
      final effectiveRate = typedRate > 0
          ? typedRate
          : (typedTotal > 0 ? typedTotal / q : 0.0);
      if (effectiveRate > 0) {
        final sellRate = double.tryParse(_manualItemSellCtrl.text.trim()) ?? 0;
        _manualItems.add({
          'name': _manualItemNameCtrl.text.trim(),
          'qty': q,
          'buyPrice': effectiveRate,
          if (sellRate > 0) 'sellPrice': sellRate,
          'unit': _manualItemUnit,
          'category': 'নিত্যপণ্য',
        });
        _manualItemNameCtrl.clear();
        _manualItemPriceCtrl.clear();
        _manualItemSellCtrl.clear();
      }
    }

    final enteredTotal = double.tryParse(_totalCtrl.text.trim()) ?? 0;
    final total = enteredTotal > 0 ? enteredTotal : _computedTotal;
    if (total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সঠিক মোট ক্রয় মূল্য (৳) লিখুন বা পণ্য কার্ট করুন'),
        ),
      );
      return;
    }

    if (_manualMode &&
        _manualItems.isEmpty &&
        _manualSummaryCtrl.text.trim().isNotEmpty) {
      _manualItems.add({
        'name': _manualSummaryCtrl.text.trim(),
        'qty': 1.0,
        'buyPrice': total,
        'unit': _manualItemUnit,
        'category': 'নিত্যপণ্য',
      });
    }

    final paid = double.tryParse(_paidCtrl.text.trim()) ?? total;
    final itemsToSave = !_manualMode && _catalogCart.isNotEmpty
        ? _catalogCart.values.toList()
        : (_manualItems.isNotEmpty ? _manualItems : null);

    final itemsSummary = !_manualMode && _catalogCart.isNotEmpty
        ? _catalogCart.values
              .map(
                (e) =>
                    '${e['name']} (${PartnerFinanceService.toBn((e['qty'] as num))} ${e['unit']})',
              )
              .join(', ')
        : (_manualItems.isNotEmpty
              ? _manualItems
                    .map(
                      (e) =>
                          '${e['name']} (${PartnerFinanceService.toBn((e['qty'] as num))}x)',
                    )
                    .join(', ')
              : _manualSummaryCtrl.text.trim());

    final finalNote = _noteCtrl.text.trim().isNotEmpty
        ? _noteCtrl.text.trim()
        : (itemsSummary.isNotEmpty ? itemsSummary : 'মালামাল ক্রয় / স্টক ইন');

    final selectedSupplier = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier' && p.id == _selectedSupplierId)
        .firstOrNull;
    if (selectedSupplier == null || selectedSupplier.name.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('অবশ্যই সাপ্লায়ারের নাম নির্বাচন করুন!'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    setState(() => _savingPurchase = true);
    final ok = await PartnerFinanceService.addPurchase(
      supplierId: selectedSupplier.id,
      supplierName: selectedSupplier.name,
      supplierMobile: selectedSupplier.phone,
      cartItems: itemsToSave,
      totalAmount: total,
      paidAmount: paid,
      accountType: _accountType,
      accountId: _selectedAccount?.id,
      note: finalNote,
    );

    if (ok && itemsToSave != null) {
      for (final item in itemsToSave) {
        await SupplierProductStore.setProductSupplier(
          productId: item['id']?.toString(),
          productName: item['name']?.toString(),
          supplierId: selectedSupplier.id,
          supplierName: selectedSupplier.name,
        );
      }
    }

    if (!mounted) return;
    setState(() => _savingPurchase = false);
    if (!ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'নতুন ক্রয় সেভ হয়েছে! স্টক ও নতুন বিক্রয় (POS)-এ যুক্ত হয়েছে ✓',
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final suppliers = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .toList();
    final activeSupp = suppliers
        .where((s) => s.id == _selectedSupplierId)
        .firstOrNull;
    final filteredSupps = suppliers.where((s) {
      final q = _supplierQuery.toLowerCase();
      return q.isEmpty ||
          s.name.toLowerCase().contains(q) ||
          s.phone.toLowerCase().contains(q);
    }).toList();

    final totalVal = double.tryParse(_totalCtrl.text.trim()) ?? _computedTotal;
    final paidVal = double.tryParse(_paidCtrl.text.trim()) ?? 0.0;
    final dueVal = (totalVal - paidVal).clamp(0.0, 99999999.0);

    // STEP 0: Clean Supplier List First -> Tap a supplier to view/add their products
    if (_step == 0) {
      final totalUnits = PartnerFinanceService.totalStockUnits;
      final totalUnitsStr = totalUnits == totalUnits.roundToDouble()
          ? PartnerFinanceService.toBn(totalUnits.round())
          : PartnerFinanceService.toBn(totalUnits);
      final totalStockVal = PartnerFinanceService.totalStockValue;

      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'পণ্য ক্রয়',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
          ),
          actions: [
            TextButton.icon(
              onPressed: _addQuickSupplier,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
              label: const Text(
                'নতুন সাপ্লায়ার',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.history_rounded),
              tooltip: 'ক্রয় হিস্ট্রি',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const PurchaseExpenseHistoryScreen(initialTab: 1),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // 2-Box Purchase Dashboard (মোট ক্রয়কৃত পণ্য | মোট ক্রয় মূল্য)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x220A3D7A),
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 15,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'মোট ক্রয়কৃত পণ্য',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '$totalUnitsStr টি',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${PartnerFinanceService.toBn(PartnerFinanceService.products.length)}টি আইটেম স্টকে',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white70,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFC2410C), Color(0xFFEA580C)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x22C2410C),
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.payments_outlined,
                                  size: 15,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'মোট ক্রয় মূল্য',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            PartnerFinanceService.formatTaka(totalStockVal),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'বর্তমান ক্রয়কৃত স্টক মূল্য',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.white70,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: TextField(
                controller: _suppSearchCtrl,
                onChanged: (v) => setState(() => _supplierQuery = v.trim()),
                decoration: InputDecoration(
                  hintText: 'সাপ্লায়ার খুঁজুন...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  filled: true,
                  fillColor: cardBg,
                  isDense: true,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'সাপ্লায়ার তালিকা (${PartnerFinanceService.toBn(filteredSupps.length)})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: mutedCol,
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() {
                      _manualMode = true;
                      _step = 1;
                    }),
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Text(
                        'ম্যানুয়াল / নিজে লিখুন →',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filteredSupps.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_shipping_outlined,
                            size: 42,
                            color: mutedCol.withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'কোনো সাপ্লায়ার পাওয়া যায়নি',
                            style: TextStyle(fontSize: 13, color: mutedCol),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: _addQuickSupplier,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('নতুন সাপ্লায়ার যোগ করুন'),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                      itemCount: filteredSupps.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final s = filteredSupps[i];
                        final hasDue = s.dueBalance < 0;
                        return InkWell(
                          onTap: () => _selectSupplierAndBrowseCatalog(s),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.all(14),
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
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: PartnerTheme.primaryIndigo
                                      .withValues(alpha: 0.12),
                                  child: Text(
                                    s.name.isNotEmpty
                                        ? s.name.substring(0, 1)
                                        : 'স',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: PartnerTheme.primaryIndigo,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.name,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        s.phone,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: mutedCol,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (hasDue) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PartnerTheme.dangerRose.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'দেনা ${PartnerFinanceService.formatTaka(s.dueBalance.abs())}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: PartnerTheme.dangerRose,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: mutedCol,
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
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => setState(() => _step = 0),
        ),
        title: const Text(
          'পণ্য ক্রয়',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'ক্রয় হিস্ট্রি',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const PurchaseExpenseHistoryScreen(initialTab: 1),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Minimalist Supplier Selector Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                key: ValueKey(
                                  'supp_${_selectedSupplierId}_${suppliers.length}',
                                ),
                                initialValue: _selectedSupplierId.isEmpty
                                    ? null
                                    : _selectedSupplierId,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'সাপ্লায়ারের নাম *',
                                  prefixIcon: const Icon(
                                    Icons.local_shipping_outlined,
                                    size: 18,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                                items: suppliers
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s.id,
                                        child: Text(
                                          s.name,
                                          style: const TextStyle(fontSize: 13),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  final picked = suppliers
                                      .where((s) => s.id == v)
                                      .firstOrNull;
                                  setState(() {
                                    _selectedSupplierId = v ?? '';
                                    if (!_supplierHasAppCatalog(picked))
                                      _manualMode = true;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: 'নতুন সাপ্লায়ার যোগ',
                              child: InkWell(
                                onTap: _addQuickSupplier,
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: PartnerTheme.primaryBlue.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: PartnerTheme.primaryBlue
                                          .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.person_add_alt_1_rounded,
                                    size: 20,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (activeSupp != null &&
                            activeSupp.dueBalance != 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            'পূর্বের দেনা: ${PartnerFinanceService.formatTaka(activeSupp.dueBalance.abs())}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: activeSupp.dueBalance < 0
                                  ? PartnerTheme.dangerRose
                                  : mutedCol,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Clean Mode Switcher
                  Row(
                    children: [
                      Expanded(
                        child: _modeSeg(
                          active: !_manualMode,
                          icon: Icons.store_mall_directory_outlined,
                          label: 'সাপ্লায়ার ক্যাটালগ',
                          borderCol: borderCol,
                          onTap: () => setState(() => _manualMode = false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _modeSeg(
                          active: _manualMode,
                          icon: Icons.edit_note_rounded,
                          label: 'ম্যানুয়াল / নিজে লিখুন',
                          borderCol: borderCol,
                          onTap: () => setState(() => _manualMode = true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 3A. Minimalist Supplier Catalog Card
                  if (!_manualMode)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => _openSupplierCatalog(activeSupp),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: PartnerTheme.primaryBlue.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: PartnerTheme.primaryBlue.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  CircleAvatar(
                                    radius: 17,
                                    backgroundColor: PartnerTheme.primaryBlue,
                                    child: Icon(
                                      Icons.shopping_cart_checkout_rounded,
                                      color: Colors.white,
                                      size: 17,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'সাপ্লায়ারের পণ্য তালিকা দেখুন ও কার্ট করুন',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: PartnerTheme.primaryBlue,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_catalogCart.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ..._catalogCart.entries.map((entry) {
                              final it = entry.value;
                              final q = (it['qty'] as num).toDouble();
                              final rate = (it['buyPrice'] as num).toDouble();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            it['name'].toString(),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            '${PartnerFinanceService.formatTaka(rate)} × ${PartnerFinanceService.toBn(q)} ${it['unit']}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: mutedCol,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      PartnerFinanceService.formatTaka(
                                        rate * q,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: Colors.grey,
                                      ),
                                      onPressed: () => setState(() {
                                        _catalogCart.remove(entry.key);
                                        _syncTotals();
                                      }),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    )
                  // 3B. Clean Manual Entry Card
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _manualItemNameCtrl,
                            decoration: InputDecoration(
                              labelText: 'কী কী পণ্য নিচ্ছেন লিখুন (যেমন: মসুর ডাল, তেল)',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _manualItemQtyCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: 'পরিমাণ *',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _manualItemUnit,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: 'একক',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    isDense: true,
                                  ),
                                  items:
                                      const [
                                            'পিস',
                                            'কেজি',
                                            'লিটার',
                                            'বস্তা',
                                            'প্যাকেট',
                                            'হালি',
                                          ]
                                          .map(
                                            (u) => DropdownMenuItem(
                                              value: u,
                                              child: Text(
                                                u,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                  onChanged: (v) => setState(
                                    () => _manualItemUnit = v ?? 'পিস',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _manualItemPriceCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: 'ক্রয় দর (৳) *',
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
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _manualItemSellCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: 'বিক্রয় দর (৳)',
                                    prefixText: '৳ ',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: _addManualItemLine,
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text('+ যোগ'),
                              ),
                            ],
                          ),
                          if (_manualItems.isNotEmpty) ...[
                            const Divider(height: 18),
                            ..._manualItems.asMap().entries.map((e) {
                              final it = e.value;
                              return Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${it['name']} (${PartnerFinanceService.toBn(it['qty'])} × ${PartnerFinanceService.formatTaka(it['buyPrice'])})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    PartnerFinanceService.formatTaka(
                                      (it['qty'] as double) *
                                          (it['buyPrice'] as double),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    onPressed: () => setState(() {
                                      _manualItems.removeAt(e.key);
                                      _syncTotals();
                                    }),
                                  ),
                                ],
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),

                  // 4. Clean Payment Card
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
                            _paySeg('paid', 'নগদ', borderCol),
                            const SizedBox(width: 6),
                            _paySeg('partial', 'আংশিক', borderCol),
                            const SizedBox(width: 6),
                            _paySeg('due', 'বাকি', borderCol),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _totalCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(
                                  () => _syncTotals(fromManualOverride: true),
                                ),
                                decoration: InputDecoration(
                                  labelText: 'মোট বিল (৳)',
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
                                controller: _paidCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'পরিশোধ (৳)',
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
                        Row(
                          children: [
                            _accPill('cash', 'ক্যাশ', cardBg, borderCol),
                            const SizedBox(width: 6),
                            _accPill('bank', 'ব্যাংক', cardBg, borderCol),
                            const SizedBox(width: 6),
                            _accPill(
                              'mfs',
                              'মোবাইল ব্যাংকিং',
                              cardBg,
                              borderCol,
                            ),
                          ],
                        ),
                        if (_accountType != 'cash') ...[
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () async {
                              final picked = await showPaymentAccountPicker(
                                context: context,
                                providerType: _accountType,
                                currentSelection: _selectedAccount,
                              );
                              if (picked != null && mounted) {
                                setState(() => _selectedAccount = picked);
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _selectedAccount != null
                                      ? const Color(0xFF28559A)
                                      : borderCol,
                                ),
                              ),
                              child: Row(
                                children: [
                                  if (_selectedAccount != null)
                                    buildAccountBrandLogo(
                                      _selectedAccount!,
                                      _accountType == 'bank',
                                      size: 30,
                                    )
                                  else
                                    Icon(
                                      _accountType == 'bank'
                                          ? Icons.account_balance_rounded
                                          : Icons.phone_android_rounded,
                                      size: 19,
                                      color: const Color(0xFF28559A),
                                    ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _selectedAccount != null
                                          ? '${_selectedAccount!.name} (${PartnerFinanceService.formatTaka(_selectedAccount!.balance)})'
                                          : (_accountType == 'bank'
                                                ? 'ব্যাংকের নাম নির্বাচন করুন *'
                                                : 'মোবাইল ব্যাংকিংয়ের নাম নির্বাচন করুন *'),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: _selectedAccount != null
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: _selectedAccount != null
                                            ? null
                                            : mutedCol,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: mutedCol,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          controller: _noteCtrl,
                          decoration: InputDecoration(
                            labelText: 'মেমো নং (ঐচ্ছিক)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Pinned Clean Footer
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(context).padding.bottom + 12,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(top: BorderSide(color: borderCol)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'মোট ক্রয় মূল্য',
                          style: TextStyle(fontSize: 11, color: mutedCol),
                        ),
                        Text(
                          PartnerFinanceService.formatTaka(totalVal),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'সাপ্লায়ার বাকি দেনা',
                          style: TextStyle(fontSize: 11, color: mutedCol),
                        ),
                        Text(
                          PartnerFinanceService.formatTaka(dueVal),
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: dueVal > 0
                                ? PartnerTheme.dangerRose
                                : PartnerTheme.primaryEmerald,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: _savePurchase,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'ক্রয় সংরক্ষণ ও স্টক আপডেট করুন ✓',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeSeg({
    required bool active,
    required IconData icon,
    required String label,
    required Color borderCol,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: active ? PartnerTheme.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? PartnerTheme.primaryBlue : borderCol,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: active ? Colors.white : Colors.grey),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : Colors.grey,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _accPill(String type, String label, Color cardBg, Color borderCol) {
    final active = _accountType == type;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _accountType = type;
          if (type == 'cash' || _selectedAccount?.type != type) {
            _selectedAccount = null;
          }
        }),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFF28559A).withValues(alpha: 0.14)
                : cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? const Color(0xFF1D438A) : borderCol,
              width: active ? 1.5 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: active ? const Color(0xFF1D438A) : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _paySeg(String mode, String label, Color borderCol) {
    final sel = _payMode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _payMode = mode;
          _syncTotals(fromManualOverride: true);
        }),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: sel ? PartnerTheme.primaryBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: sel ? PartnerTheme.primaryBlue : borderCol,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: sel ? Colors.white : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
}
