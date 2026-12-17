import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';

// ─────────────────────────────────────────────────────────────────────────────
// RETURN LIST SCREEN (clean product picker + history)
// ─────────────────────────────────────────────────────────────────────────────
class ReturnScreen extends StatefulWidget {
  final bool isPurchaseReturn;

  const ReturnScreen({super.key, required this.isPurchaseReturn});

  @override
  State<ReturnScreen> createState() => _ReturnScreenState();
}

class _ReturnScreenState extends State<ReturnScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _datePreset = 'all';
  DateTimeRange? _customRange;
  late String _selectedPartyId;

  @override
  void initState() {
    super.initState();
    _syncDefaultParty();
  }

  @override
  void didUpdateWidget(covariant ReturnScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPurchaseReturn != widget.isPurchaseReturn) {
      _syncDefaultParty();
    }
  }

  void _syncDefaultParty() {
    if (widget.isPurchaseReturn) {
      final sups =
          PartnerFinanceService.parties.where((p) => p.type == 'supplier').toList();
      _selectedPartyId = sups.isNotEmpty ? sups.first.id : '';
    } else {
      _selectedPartyId = 'walking';
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  ({DateTime? start, DateTime? end}) _resolveDateBounds(DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    switch (_datePreset) {
      case 'today':
        return (start: todayStart, end: todayEnd);
      case 'yesterday':
        final y = todayStart.subtract(const Duration(days: 1));
        return (start: y, end: DateTime(y.year, y.month, y.day, 23, 59, 59, 999));
      case 'week':
        return (start: todayStart.subtract(const Duration(days: 6)), end: todayEnd);
      case 'month':
        return (start: DateTime(now.year, now.month, 1), end: todayEnd);
      case 'custom':
        if (_customRange != null) {
          final s = DateTime(_customRange!.start.year, _customRange!.start.month,
              _customRange!.start.day);
          final e = DateTime(_customRange!.end.year, _customRange!.end.month,
              _customRange!.end.day, 23, 59, 59, 999);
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
          DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
      helpText: 'তারিখ অনুযায়ী ফেরত ফিল্টার',
      confirmText: 'ফিল্টার',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _datePreset = 'custom';
      });
    }
  }

  Future<void> _openReturnPage(BusinessProduct p) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReturnDetailPage(
          product: p,
          isPurchaseReturn: widget.isPurchaseReturn,
          initialPartyId: _selectedPartyId,
          onPartyChanged: (id) => setState(() => _selectedPartyId = id),
        ),
      ),
    );
    if (result == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accentColor =
        widget.isPurchaseReturn ? PartnerTheme.primaryIndigo : PartnerTheme.dangerRose;

    final q = _searchQuery.toLowerCase();
    final partyType = widget.isPurchaseReturn ? 'supplier' : 'customer';
    final matchingParties = PartnerFinanceService.parties.where((p) {
      if (p.type != partyType) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) || p.phone.toLowerCase().contains(q);
    }).toList();

    final matchingInvoiceMatches = PartnerFinanceService.invoices.where((inv) {
      if (q.isEmpty) return false;
      return inv.invoiceNo.toLowerCase().contains(q) ||
          inv.customerName.toLowerCase().contains(q) ||
          inv.customerPhone.toLowerCase().contains(q);
    }).toList();

    final filteredProducts = PartnerFinanceService.products.where((p) {
      if (q.isEmpty) return true;
      if (p.name.toLowerCase().contains(q) || p.category.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q)) {
        return true;
      }
      // If user searched a customer/supplier/voucher, keep products accessible for quick return
      return matchingParties.isNotEmpty || matchingInvoiceMatches.isNotEmpty;
    }).toList();

    final now = DateTime.now();
    final bounds = _resolveDateBounds(now);
    final returnHistory = PartnerFinanceService.transactions.where((t) {
      final isMatchType = widget.isPurchaseReturn
          ? t.id.startsWith('RET-PUR')
          : (t.id.startsWith('RET-SALE') || t.id.startsWith('RET-EX'));
      if (!isMatchType) return false;
      if (q.isNotEmpty) {
        final directHit = t.customerName.toLowerCase().contains(q) ||
            t.note.toLowerCase().contains(q) ||
            t.id.toLowerCase().contains(q);
        final partyHit = matchingParties.any((p) =>
            t.partyId == p.id || t.customerName.toLowerCase().contains(p.name.toLowerCase()));
        if (!directHit && !partyHit) return false;
      }
      if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
      if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isPurchaseReturn ? 'ক্রয় ফেরত' : 'বিক্রয় ফেরত',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          // ── Search (Name, Phone, Voucher) + Clean 3-Option Date Bar ──────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: widget.isPurchaseReturn
                        ? 'সাপ্লায়ারের নাম, মোবাইল বা ভাউচার খুঁজুন...'
                        : 'ক্রেতার নাম, মোবাইল বা ভাউচার খুঁজুন...',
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
                    border:
                        OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 8),
                // Clean 3-Option Period Bar: আজ | এই মাস | তারিখ ফিল্টার
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _datePreset = _datePreset == 'today' ? 'all' : 'today'),
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _datePreset == 'today' ? accentColor : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'আজ',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _datePreset == 'today' ? Colors.white : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _datePreset = _datePreset == 'month' ? 'all' : 'month'),
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _datePreset == 'month' ? accentColor : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'এই মাস',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _datePreset == 'month' ? Colors.white : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 2,
                        child: InkWell(
                          onTap: _pickCustomDateRange,
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                            decoration: BoxDecoration(
                              color: _datePreset == 'custom' ? accentColor : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.date_range_rounded,
                                  size: 14,
                                  color: _datePreset == 'custom' ? Colors.white : accentColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'তারিখ ফিল্টার',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: _datePreset == 'custom' ? Colors.white : null,
                                    ),
                                    overflow: TextOverflow.ellipsis,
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
                // Prominent Customer / Supplier Strip (shows names & phones clearly!)
                if (matchingParties.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: matchingParties.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, idx) {
                        final party = matchingParties[idx];
                        final selected = _selectedPartyId == party.id;
                        return InkWell(
                          onTap: () => setState(() => _selectedPartyId = party.id),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: selected ? accentColor : cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: selected ? accentColor : borderCol),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  widget.isPurchaseReturn
                                      ? Icons.local_shipping_outlined
                                      : Icons.person_outline_rounded,
                                  size: 14,
                                  color: selected ? Colors.white : accentColor,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  party.name,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: selected ? Colors.white : null,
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
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
              children: [
                // ── Section header ───────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'পণ্য নির্বাচন করুন',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: accentColor),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${PartnerFinanceService.toBn(filteredProducts.length)}টি পণ্য',
                        style: TextStyle(fontSize: 11, color: mutedCol),
                      ),
                    ],
                  ),
                ),

                // ── Product cards ────────────────────────────────────────
                ...filteredProducts.map((p) => _ProductReturnCard(
                      product: p,
                      isPurchaseReturn: widget.isPurchaseReturn,
                      accentColor: accentColor,
                      cardBg: cardBg,
                      borderCol: borderCol,
                      mutedCol: mutedCol,
                      isDark: isDark,
                      onTap: () => _openReturnPage(p),
                    )),

                const SizedBox(height: 18),

                // ── Return history header ────────────────────────────────
                Row(
                  children: [
                    Text(
                      widget.isPurchaseReturn ? 'ক্রয় ফেরতের ইতিহাস' : 'বিক্রয় ফেরতের ইতিহাস',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        PartnerFinanceService.toBn(returnHistory.length),
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: accentColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // ── History list ─────────────────────────────────────────
                if (returnHistory.isEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderCol),
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.assignment_return_outlined,
                              size: 32, color: mutedCol.withValues(alpha: 0.5)),
                          const SizedBox(height: 8),
                          Text(
                            'এই সময়কালে কোনো ফেরত নেই',
                            style: TextStyle(fontSize: 12, color: mutedCol),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...returnHistory.map((t) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.assignment_return_outlined,
                                  size: 17, color: accentColor),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.customerName,
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800),
                                      overflow: TextOverflow.ellipsis),
                                  Text(
                                      '${t.note} • ${PartnerFinanceService.formatBnDateTime(t.timestamp)}',
                                      style: TextStyle(
                                          fontSize: 10.5, color: mutedCol),
                                      overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            Text(
                              PartnerFinanceService.formatTaka(t.amount),
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: accentColor),
                            ),
                          ],
                        ),
                      )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Product return card widget
// ─────────────────────────────────────────────────────────────────────────────
class _ProductReturnCard extends StatelessWidget {
  final BusinessProduct product;
  final bool isPurchaseReturn;
  final Color accentColor;
  final Color cardBg;
  final Color borderCol;
  final Color mutedCol;
  final bool isDark;
  final VoidCallback onTap;

  const _ProductReturnCard({
    required this.product,
    required this.isPurchaseReturn,
    required this.accentColor,
    required this.cardBg,
    required this.borderCol,
    required this.mutedCol,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final imgPath = product.imageAsset?.isNotEmpty == true
        ? product.imageAsset!
        : PartnerFinanceService.defaultImageForProduct(
            product.name, product.category);
    final price =
        isPurchaseReturn ? product.buyPrice : product.sellPrice;
    final lowStock = product.stock <= 5;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Crisp product photo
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
                child: ProductImageThumb(imagePath: imgPath),
              ),
              const SizedBox(width: 12),
              // Clean structured title + visual pills
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            PartnerFinanceService.formatTaka(price),
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: accentColor),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: (lowStock
                                    ? PartnerTheme.dangerRose
                                    : PartnerTheme.primaryEmerald)
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '${PartnerFinanceService.toBn(product.stock)} ${product.unit}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: lowStock
                                  ? PartnerTheme.dangerRose
                                  : PartnerTheme.primaryEmerald,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Clean icon action pill
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.assignment_return_outlined,
                  size: 18,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RETURN DETAIL PAGE (full-page, clean UI)
// ─────────────────────────────────────────────────────────────────────────────
class ReturnDetailPage extends StatefulWidget {
  final BusinessProduct product;
  final bool isPurchaseReturn;
  final String initialPartyId;
  final void Function(String id) onPartyChanged;

  const ReturnDetailPage({
    super.key,
    required this.product,
    required this.isPurchaseReturn,
    required this.initialPartyId,
    required this.onPartyChanged,
  });

  @override
  State<ReturnDetailPage> createState() => _ReturnDetailPageState();
}

class _ReturnDetailPageState extends State<ReturnDetailPage> {
  final _formKey = GlobalKey<FormState>();
  final _qtyCtrl = TextEditingController(text: '1');
  final _rateCtrl = TextEditingController();
  final _exQtyCtrl = TextEditingController(text: '1');
  final _exRateCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  static const List<String> _saleReasons = [
    'ভুল অর্ডার',
    'ক্ষতিগ্রস্ত পণ্য',
    'কাস্টমার রিকোয়েস্ট',
    'মেয়াদোত্তীর্ণ পণ্য',
    'অন্যান্য কারণ',
  ];
  static const List<String> _purchaseReasons = [
    'ক্ষতিগ্রস্ত পণ্য',
    'মেয়াদোত্তীর্ণ পণ্য',
    'ভুল অর্ডার',
    'ওজন/পরিমাণ কম',
    'অন্যান্য কারণ',
  ];

  bool _isExchange = false;
  late String _selectedPartyId;
  late String _selectedReason;
  String _settlementMode = 'ক্যাশ';
  String? _exchangeProdId;
  bool _saving = false;

  List<String> get _reasons =>
      widget.isPurchaseReturn ? _purchaseReasons : _saleReasons;

  @override
  void initState() {
    super.initState();
    _selectedPartyId = widget.initialPartyId;
    _selectedReason = _reasons.first;
    final defaultRate = widget.isPurchaseReturn
        ? widget.product.buyPrice
        : widget.product.sellPrice;
    _rateCtrl.text = defaultRate.toStringAsFixed(0);

    final allProds = PartnerFinanceService.products;
    _exchangeProdId =
        allProds.where((x) => x.id != widget.product.id).firstOrNull?.id ??
            widget.product.id;
    final exProd =
        allProds.where((x) => x.id == _exchangeProdId).firstOrNull;
    _exRateCtrl.text = ((widget.isPurchaseReturn
                ? exProd?.buyPrice
                : exProd?.sellPrice) ??
            0)
        .toStringAsFixed(0);

    if (widget.isPurchaseReturn || _selectedPartyId != 'walking') {
      _settlementMode = 'বাকি সমন্বয়';
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _exQtyCtrl.dispose();
    _exRateCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _retQty => double.tryParse(_qtyCtrl.text.trim()) ?? 0;
  double get _retRate => double.tryParse(_rateCtrl.text.trim()) ?? 0;
  double get _retTotal => _retQty * _retRate;
  double get _exQty => double.tryParse(_exQtyCtrl.text.trim()) ?? 0;
  double get _exRate => double.tryParse(_exRateCtrl.text.trim()) ?? 0;
  double get _exTotal => _isExchange ? _exQty * _exRate : 0;
  double get _netDiff => _exTotal - _retTotal;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_retQty <= 0) return;
    setState(() => _saving = true);

    final partiesList = PartnerFinanceService.parties
        .where((pt) =>
            pt.type == (widget.isPurchaseReturn ? 'supplier' : 'customer'))
        .toList();

    String pName = 'সাধারণ ক্রেতা';
    if (_selectedPartyId != 'walking') {
      final match =
          partiesList.where((pt) => pt.id == _selectedPartyId).firstOrNull;
      if (match != null) pName = match.name;
    }

    final reasonFinal = _noteCtrl.text.trim().isEmpty
        ? _selectedReason
        : '$_selectedReason — ${_noteCtrl.text.trim()}';

    final adjMode = _settlementMode == 'বাকি সমন্বয়'
        ? 'due'
        : _settlementMode == 'বিকাশ/নগদ'
            ? 'mfs'
            : _settlementMode == 'ব্যাংক'
                ? 'bank'
                : 'cash';

    bool ok;
    if (widget.isPurchaseReturn) {
      ok = await PartnerFinanceService.recordPurchaseReturn(
        supplierId: _selectedPartyId,
        supplierName: pName,
        productId: widget.product.id,
        qty: _retQty,
        rate: _retRate,
        isExchange: _isExchange,
        exchangeProductId: _exchangeProdId,
        exchangeQty: _exQty,
        exchangeRate: _exRate,
        reason: reasonFinal,
        adjustmentMode: adjMode,
      );
    } else {
      ok = await PartnerFinanceService.recordSaleReturn(
        partyId: _selectedPartyId,
        partyName: pName,
        productId: widget.product.id,
        qty: _retQty,
        rate: _retRate,
        isExchange: _isExchange,
        exchangeProductId: _exchangeProdId,
        exchangeQty: _exQty,
        exchangeRate: _exRate,
        reason: reasonFinal,
        adjustmentMode: adjMode,
      );
    }

    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return; // error notice already shown; no false success
    }
    widget.onPartyChanged(_selectedPartyId);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '${widget.product.name} — ${PartnerFinanceService.formatTaka(_retTotal)} ফেরত সম্পন্ন!'),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accentColor = widget.isPurchaseReturn
        ? PartnerTheme.primaryIndigo
        : PartnerTheme.dangerRose;
    final surfaceBg =
        isDark ? const Color(0xFF0D1526) : const Color(0xFFF8FAFC);

    final imgPath = widget.product.imageAsset?.isNotEmpty == true
        ? widget.product.imageAsset!
        : PartnerFinanceService.defaultImageForProduct(
            widget.product.name, widget.product.category);

    final allProds = PartnerFinanceService.products;
    final partiesList = PartnerFinanceService.parties
        .where((pt) =>
            pt.type == (widget.isPurchaseReturn ? 'supplier' : 'customer'))
        .toList();

    // Build safe party items (no duplicates)
    final seenIds = <String>{};
    final partyItems = <DropdownMenuItem<String>>[];
    if (!widget.isPurchaseReturn) {
      seenIds.add('walking');
      partyItems.add(const DropdownMenuItem(
        value: 'walking',
        child: Text('সাধারণ ক্রেতা (নগদ ফেরত)', overflow: TextOverflow.ellipsis),
      ));
    }
    for (final pt in partiesList) {
      if (seenIds.add(pt.id)) {
        partyItems.add(DropdownMenuItem(
          value: pt.id,
          child: Text('${pt.name} (${pt.phone})', overflow: TextOverflow.ellipsis),
        ));
      }
    }
    final validPartyVal = seenIds.contains(_selectedPartyId)
        ? _selectedPartyId
        : (partyItems.isNotEmpty ? partyItems.first.value : null);

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: accentColor,
        foregroundColor: Colors.white,
        title: Text(
          widget.isPurchaseReturn ? 'ক্রয় ফেরত নিশ্চিত করুন' : 'বিক্রয় ফেরত নিশ্চিত করুন',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Product summary card ─────────────────────────────────
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.15 : 0.07),
                  borderRadius: BorderRadius.circular(18),
                  border:
                      Border.all(color: accentColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E293B)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 6)
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ProductImageThumb(imagePath: imgPath),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.product.name,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 3),
                          Text(
                            '${widget.product.category}  •  মজুদ: ${PartnerFinanceService.toBn(widget.product.stock)} ${widget.product.unit}',
                            style: TextStyle(fontSize: 11, color: mutedCol),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          PartnerFinanceService.formatTaka(
                              widget.isPurchaseReturn
                                  ? widget.product.buyPrice
                                  : widget.product.sellPrice),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: accentColor),
                        ),
                        Text(
                          widget.isPurchaseReturn ? 'ক্রয়দর' : 'বিক্রয়দর',
                          style: TextStyle(fontSize: 10, color: mutedCol),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── Party picker ─────────────────────────────────────────
              _sectionLabel(
                  widget.isPurchaseReturn ? 'সাপ্লায়ার' : 'কাস্টমার নির্বাচন',
                  Icons.person_outline_rounded,
                  mutedCol),
              const SizedBox(height: 8),
              _card(
                cardBg: cardBg,
                borderCol: borderCol,
                child: DropdownButtonFormField<String>(
                  initialValue: validPartyVal,
                  isExpanded: true,
                  decoration: _inputDec(
                      widget.isPurchaseReturn ? 'সাপ্লায়ার' : 'কাস্টমার',
                      Icons.person_outline_rounded,
                      isDark,
                      borderCol),
                  items: partyItems,
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _selectedPartyId = v;
                      if (v != 'walking') {
                        _settlementMode = 'বাকি সমন্বয়';
                      }
                    });
                  },
                ),
              ),
              const SizedBox(height: 16),

              // ── Return type toggle ───────────────────────────────────
              _sectionLabel('ফেরতের ধরন', Icons.swap_horiz_rounded, mutedCol),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _typeButton(
                      label: 'সম্পূর্ণ ফেরত',
                      icon: Icons.assignment_return_outlined,
                      selected: !_isExchange,
                      color: accentColor,
                      onTap: () => setState(() => _isExchange = false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _typeButton(
                      label: 'বদল / এক্সচেঞ্জ',
                      icon: Icons.swap_horiz_rounded,
                      selected: _isExchange,
                      color: PartnerTheme.primaryBlue,
                      onTap: () => setState(() => _isExchange = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Return qty + rate ────────────────────────────────────
              _sectionLabel('ফেরতের পরিমাণ ও দর', Icons.straighten_rounded, mutedCol),
              const SizedBox(height: 8),
              _card(
                cardBg: cardBg,
                borderCol: borderCol,
                child: Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: _inputDec(
                            'পরিমাণ (${widget.product.unit})',
                            Icons.numbers_rounded,
                            isDark,
                            borderCol),
                        validator: (v) {
                          final d = double.tryParse(v?.trim() ?? '');
                          return (d == null || d <= 0) ? 'পরিমাণ দিন' : null;
                        },
                      ),
                    ),
                    Container(width: 1, height: 48, color: borderCol),
                    Expanded(
                      child: TextFormField(
                        controller: _rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: _inputDec(
                            'একক দর (৳)', Icons.sell_outlined, isDark, borderCol,
                            prefix: '৳ '),
                        validator: (v) {
                          final d = double.tryParse(v?.trim() ?? '');
                          return (d == null || d < 0) ? 'দর দিন' : null;
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Live total
              if (_retQty > 0 && _retRate > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    'মোট ফেরত: ${PartnerFinanceService.formatTaka(_retTotal)}',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: accentColor),
                  ),
                ),
              const SizedBox(height: 16),

              // ── Exchange product (if বদল mode) ───────────────────────
              if (_isExchange) ...[
                _sectionLabel('বদলে দেওয়া পণ্য', Icons.swap_horiz_rounded,
                    PartnerTheme.primaryBlue),
                const SizedBox(height: 8),
                _card(
                  cardBg: cardBg,
                  borderCol:
                      PartnerTheme.primaryBlue.withValues(alpha: 0.3),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _exchangeProdId,
                        isExpanded: true,
                        decoration: _inputDec('পরিবর্তিত পণ্য',
                            Icons.inventory_2_outlined, isDark, borderCol),
                        items: allProds
                            .map((x) => DropdownMenuItem(
                                value: x.id,
                                child: Text(x.name,
                                    overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          final np =
                              allProds.firstWhere((x) => x.id == v);
                          setState(() {
                            _exchangeProdId = v;
                            _exRateCtrl.text =
                                (widget.isPurchaseReturn
                                        ? np.buyPrice
                                        : np.sellPrice)
                                    .toStringAsFixed(0);
                          });
                        },
                      ),
                      Divider(height: 1, color: borderCol),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _exQtyCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: _inputDec('বদল পরিমাণ',
                                  Icons.numbers_rounded, isDark, borderCol),
                            ),
                          ),
                          Container(width: 1, height: 48, color: borderCol),
                          Expanded(
                            child: TextFormField(
                              controller: _exRateCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: _inputDec('বদল দর (৳)',
                                  Icons.sell_outlined, isDark, borderCol,
                                  prefix: '৳ '),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Net diff
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Row(
                    children: [
                      Icon(
                        _netDiff == 0
                            ? Icons.balance_rounded
                            : _netDiff > 0
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                        size: 14,
                        color: _netDiff == 0
                            ? mutedCol
                            : _netDiff > 0
                                ? PartnerTheme.primaryEmerald
                                : accentColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _netDiff == 0
                            ? 'সমান সমান বদল'
                            : _netDiff > 0
                                ? 'বাড়তি: +${PartnerFinanceService.formatTaka(_netDiff)}'
                                : 'ফেরত প্রাপ্য: ${PartnerFinanceService.formatTaka(_netDiff.abs())}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _netDiff == 0
                              ? mutedCol
                              : _netDiff > 0
                                  ? PartnerTheme.primaryEmerald
                                  : accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // ── Return reason (dropdown) ──────────────────────────────
              _sectionLabel('ফেরতের কারণ', Icons.help_outline_rounded, mutedCol),
              const SizedBox(height: 8),
              _card(
                cardBg: cardBg,
                borderCol: borderCol,
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _selectedReason,
                      isExpanded: true,
                      decoration: _inputDec('কেন ফেরত হলো?',
                          Icons.help_outline_rounded, isDark, borderCol),
                      items: _reasons
                          .map((r) => DropdownMenuItem(
                              value: r,
                              child: Text(r,
                                  overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedReason = v ?? _reasons.first),
                    ),
                    Divider(height: 1, color: borderCol),
                    TextFormField(
                      controller: _noteCtrl,
                      decoration: _inputDec(
                          'অতিরিক্ত নোট (ঐচ্ছিক)',
                          Icons.notes_rounded,
                          isDark,
                          borderCol),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Settlement mode (dropdown) ───────────────────────────
              _sectionLabel('টাকা সমন্বয়', Icons.payments_outlined, mutedCol),
              const SizedBox(height: 8),
              _card(
                cardBg: cardBg,
                borderCol: borderCol,
                child: Builder(
                  builder: (_) {
                    final opts = [
                      if (_selectedPartyId != 'walking') 'বাকি সমন্বয়',
                      'ক্যাশ',
                      'বিকাশ/নগদ',
                      'ব্যাংক',
                    ];
                    final validMode =
                        opts.contains(_settlementMode) ? _settlementMode : opts.first;
                    return DropdownButtonFormField<String>(
                      key: ValueKey('settle_${_selectedPartyId}_$validMode'),
                      initialValue: validMode,
                      isExpanded: true,
                      decoration: _inputDec('সমন্বয়ের মাধ্যম',
                          Icons.payments_outlined, isDark, borderCol),
                      items: opts
                          .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _settlementMode = v);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 28),

              // ── Submit button ────────────────────────────────────────
              ElevatedButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.check_rounded, size: 20),
                label: Text(
                  _isExchange
                      ? 'বদল / ম্যানুয়াল ফেরত নিশ্চিত করুন'
                      : 'সম্পূর্ণ ফেরত নিশ্চিত করুন (${PartnerFinanceService.formatTaka(_retTotal)})',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _sectionLabel(String title, IconData icon, Color mutedCol) {
    return Row(
      children: [
        Icon(icon, size: 15, color: mutedCol),
        const SizedBox(width: 6),
        Text(title,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: mutedCol)),
      ],
    );
  }

  Widget _card({
    required Color cardBg,
    required Color borderCol,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: child,
    );
  }

  Widget _typeButton({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color:
              selected ? color.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? color : const Color(0xFFE6EBF4),
              width: selected ? 1.8 : 1.0),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: selected ? color : const Color(0xFF94A3B8)),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? color : const Color(0xFF94A3B8))),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDec(
    String label,
    IconData icon,
    bool isDark,
    Color borderCol, {
    String? prefix,
  }) {
    return InputDecoration(
      labelText: label,
      prefixText: prefix,
      prefixIcon: Icon(icon, size: 18),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
