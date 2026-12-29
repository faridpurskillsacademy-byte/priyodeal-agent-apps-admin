import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';
import 'invoice_voucher_screen.dart';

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
  String _datePreset = 'month'; // day, month, year, custom
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  late String _selectedPartyId;

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  String _bn2(int n) => PartnerFinanceService.toBn(n).padLeft(2, '০');

  String _fmtBnDayMonthYear(DateTime d) =>
      '${_bn2(d.day)} ${_bnMonths[d.month - 1]}, ${PartnerFinanceService.toBn(d.year % 100)}';

  String get _rangeHeaderText {
    switch (_datePreset) {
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
      _selectedPartyId = '';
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
    switch (_datePreset) {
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

  Future<void> _openReturnPage(
    BusinessProduct p, {
    String? partyIdOverride,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReturnDetailPage(
          product: p,
          isPurchaseReturn: widget.isPurchaseReturn,
          initialPartyId: partyIdOverride ?? _selectedPartyId,
          onPartyChanged: (id) => setState(() => _selectedPartyId = id),
        ),
      ),
    );
    if (result == true && mounted) setState(() {});
  }

  String _resolvePartyIdForInvoice(BusinessSaleInvoice inv) {
    final phone = inv.customerPhone.trim();
    final name = inv.customerName.trim().toLowerCase();
    for (final p in PartnerFinanceService.parties) {
      if (p.type != 'customer') continue;
      if (phone.isNotEmpty && p.phone.trim() == phone) return p.id;
      if (name.isNotEmpty && p.name.trim().toLowerCase() == name) return p.id;
    }
    return 'walking';
  }

  BusinessProduct _resolveProductForInvoiceItem(Map<String, dynamic> item) {
    final prodId = (item['productId'] ?? item['product_id'] ?? item['id'] ?? '').toString();
    final name = (item['name'] ?? item['productName'] ?? 'পণ্য').toString();
    final price = double.tryParse((item['price'] ?? item['rate'] ?? item['unitPrice'] ?? 0).toString()) ?? 0;

    if (prodId.isNotEmpty) {
      final byId = PartnerFinanceService.products.where((p) => p.id == prodId).firstOrNull;
      if (byId != null) return byId;
    }
    final byName = PartnerFinanceService.products
        .where((p) => p.name.trim().toLowerCase() == name.trim().toLowerCase())
        .firstOrNull;
    if (byName != null) return byName;

    return BusinessProduct(
      id: prodId.isNotEmpty ? prodId : 'inv_${name.hashCode}',
      name: name,
      stock: 0,
      buyPrice: price,
      sellPrice: price,
    );
  }

  void _openReturnFromInvoice(BusinessSaleInvoice inv) {
    final partyId = _resolvePartyIdForInvoice(inv);
    if (inv.items.length == 1) {
      _openReturnPage(
        _resolveProductForInvoiceItem(inv.items.first),
        partyIdOverride: partyId,
      );
      return;
    }
    if (inv.items.isEmpty) {
      if (PartnerFinanceService.products.isNotEmpty) {
        _openReturnPage(PartnerFinanceService.products.first, partyIdOverride: partyId);
      }
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) {
          final isDarkSheet = Theme.of(ctx).brightness == Brightness.dark;
          final sheetBg = isDarkSheet ? const Color(0xFF0F172A) : Colors.white;
          final borderSheet =
              isDarkSheet ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
          return Container(
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ইনভয়েস: ${inv.invoiceNo}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.primaryBlue,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${inv.customerName.isEmpty ? 'সাধারণ ক্রেতা' : inv.customerName}${inv.customerPhone.isNotEmpty ? ' • ${inv.customerPhone}' : ''}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${PartnerFinanceService.formatBnDateTime(inv.date)} • মোট: ${PartnerFinanceService.formatTaka(inv.total)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close_rounded, size: 22),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => InvoiceVoucherScreen(invoice: inv),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PartnerTheme.primaryBlue,
                        side: const BorderSide(color: PartnerTheme.primaryBlue),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text(
                        'সম্পূর্ণ ভাউচার দেখুন',
                        style: TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: Text(
                    'ফেরত বা এক্সচেঞ্জ করার জন্য পণ্য নির্বাচন করুন:',
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                    itemCount: inv.items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final it = inv.items[i];
                      final itemName =
                          (it['name'] ?? it['productName'] ?? 'পণ্য')
                              .toString();
                      final qty = double.tryParse(
                              (it['qty'] ?? it['quantity'] ?? 1).toString()) ??
                          1;
                      final rate = double.tryParse(
                              (it['price'] ?? it['rate'] ?? it['unitPrice'] ?? 0)
                                  .toString()) ??
                          0;
                      return Container(
                        decoration: BoxDecoration(
                          color: isDarkSheet
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderSheet),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          title: Text(
                            itemName,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'পরিমাণ: ${PartnerFinanceService.toBn(qty == qty.roundToDouble() ? qty.toInt() : qty)} × ${PartnerFinanceService.formatTaka(rate)} = ${PartnerFinanceService.formatTaka(qty * rate)}',
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: PartnerTheme.brandOrange,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'ফেরত / বদল',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _openReturnPage(
                              _resolveProductForInvoiceItem(it),
                              partyIdOverride: partyId,
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _exportReturns({
    required List<LedgerTransaction> returnHistory,
    required List<BusinessSaleInvoice> salesHistory,
    required List<LedgerTransaction> purchaseHistory,
    required bool isExcel,
  }) async {
    try {
      final title = widget.isPurchaseReturn
          ? 'ক্রয় ফেরত রিপোর্ট ($_rangeHeaderText)'
          : 'বিক্রয় ফেরত রিপোর্ট ($_rangeHeaderText)';
      final headers = ['আইডি', 'বিবরণ / পার্টি', 'তারিখ', 'ধরণ', 'টাকা'];
      final rows = <List<String>>[
        ...returnHistory.map((t) => [
              t.id,
              '${t.customerName}${t.note.isNotEmpty ? ' (${t.note})' : ''}',
              PartnerFinanceService.formatBnDateTime(t.timestamp),
              widget.isPurchaseReturn ? 'ক্রয় ফেরত' : 'বিক্রয় ফেরত',
              PartnerFinanceService.formatTaka(t.amount),
            ]),
        if (returnHistory.isEmpty && !widget.isPurchaseReturn)
          ...salesHistory.map((inv) => [
                inv.invoiceNo,
                inv.customerName,
                PartnerFinanceService.formatBnDateTime(inv.date),
                'বিক্রির বিল',
                PartnerFinanceService.formatTaka(inv.total),
              ]),
        if (returnHistory.isEmpty && widget.isPurchaseReturn)
          ...purchaseHistory.map((t) => [
                t.id,
                '${t.customerName}${t.note.isNotEmpty ? ' (${t.note})' : ''}',
                PartnerFinanceService.formatBnDateTime(t.timestamp),
                'ক্রয়ের বিল',
                PartnerFinanceService.formatTaka(t.amount),
              ]),
      ];
      final totalReturn = returnHistory.fold(0.0, (s, t) => s + t.amount);
      final totals = [
        'মোট ফেরত এন্ট্রি: ${PartnerFinanceService.toBn(returnHistory.length)}টি',
        'মোট ফেরত মূল্য: ${PartnerFinanceService.formatTaka(totalReturn)}',
      ];
      if (isExcel) {
        await ReportExport.shareExcel(
          title: title,
          headers: headers,
          rows: rows,
          totals: totals,
          filePrefix: widget.isPurchaseReturn ? 'purchase-return' : 'sale-return',
        );
      } else {
        await ReportExport.sharePdf(
          title: title,
          subtitle: 'মোট ফেরত: ${PartnerFinanceService.toBn(returnHistory.length)}টি',
          headers: headers,
          rows: rows,
          totals: totals,
          filePrefix: widget.isPurchaseReturn ? 'purchase-return' : 'sale-return',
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

  void _openReturnFromPurchase(LedgerTransaction tx) {
    final supplierId = (tx.partyId != null && tx.partyId!.isNotEmpty)
        ? tx.partyId!
        : _selectedPartyId;
    final matchedProd = PartnerFinanceService.products.where((p) {
      final n = p.name.trim().toLowerCase();
      return tx.note.toLowerCase().contains(n) ||
          tx.customerName.toLowerCase().contains(n);
    }).firstOrNull;
    if (matchedProd != null) {
      _openReturnPage(matchedProd, partyIdOverride: supplierId);
      return;
    }
    if (PartnerFinanceService.products.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ক্রয় ফেরত — ID: ${tx.id}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                        Text(
                          '${tx.customerName} • ${PartnerFinanceService.formatTaka(tx.amount)}',
                          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'ফেরত দেওয়ার পণ্য নির্বাচন করুন:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  itemCount: PartnerFinanceService.products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final prod = PartnerFinanceService.products[i];
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      title: Text(prod.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('ক্রয়মূল্য: ${PartnerFinanceService.formatTaka(prod.buyPrice)} • স্টক: ${PartnerFinanceService.toBn(prod.stock)}'),
                      trailing: const Icon(Icons.assignment_return_outlined, color: PartnerTheme.primaryBlue),
                      onTap: () {
                        Navigator.pop(ctx);
                        _openReturnPage(prod, partyIdOverride: supplierId);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accentColor =
        widget.isPurchaseReturn ? PartnerTheme.primaryBlue : PartnerTheme.brandOrange;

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
    final salesHistory = PartnerFinanceService.invoices.where((inv) {
      if (inv.isCancelled) return false;
      if (bounds.start != null && inv.date.isBefore(bounds.start!)) return false;
      if (bounds.end != null && inv.date.isAfter(bounds.end!)) return false;
      if (!widget.isPurchaseReturn &&
          _selectedPartyId.isNotEmpty &&
          _selectedPartyId != 'walking') {
        final selParty = PartnerFinanceService.parties
            .where((p) => p.id == _selectedPartyId)
            .firstOrNull;
        if (selParty != null) {
          final matchPhone = selParty.phone.trim().isNotEmpty &&
              inv.customerPhone.trim() == selParty.phone.trim();
          final matchName = inv.customerName.trim().toLowerCase() ==
              selParty.name.trim().toLowerCase();
          if (!matchPhone && !matchName) return false;
        }
      }
      if (q.isNotEmpty) {
        final itemHit = inv.items.any((it) =>
            (it['name'] ?? it['productName'] ?? '').toString().toLowerCase().contains(q));
        final hit = inv.invoiceNo.toLowerCase().contains(q) ||
            inv.customerName.toLowerCase().contains(q) ||
            inv.customerPhone.toLowerCase().contains(q) ||
            itemHit;
        if (!hit) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final returnHistory = PartnerFinanceService.transactions.where((t) {
      final isMatchType = widget.isPurchaseReturn
          ? (t.id.startsWith('RET-PUR') ||
              t.note.contains('ক্রয় ফেরত') ||
              t.note.contains('ক্রয় ফেরত'))
          : (t.id.startsWith('RET-SALE') ||
              t.id.startsWith('RET-EX') ||
              t.note.contains('বিক্রয় ফেরত') ||
              t.note.contains('বিক্রয় ফেরত'));
      if (!isMatchType) return false;
      if (_selectedPartyId.isNotEmpty && _selectedPartyId != 'walking') {
        final selParty = PartnerFinanceService.parties
            .where((p) => p.id == _selectedPartyId)
            .firstOrNull;
        if (selParty != null) {
          final matchId = t.partyId == selParty.id;
          final matchName = t.customerName
              .toLowerCase()
              .contains(selParty.name.trim().toLowerCase());
          if (!matchId && !matchName) return false;
        }
      }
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

    // Primary source of truth from GET /returns API records (with actual qty & amount)
    final apiReturns = PartnerFinanceService.returns.where((r) {
      final rawType = '${r['return_type'] ?? r['type'] ?? ''}'.toLowerCase();
      final isPur = rawType.contains('purchase') || rawType.contains('pur');
      if (widget.isPurchaseReturn != isPur) return false;

      final dtStr = '${r['date'] ?? r['created_at'] ?? ''}';
      final dt = DateTime.tryParse(dtStr);
      if (dt != null) {
        if (bounds.start != null && dt.isBefore(bounds.start!)) return false;
        if (bounds.end != null && dt.isAfter(bounds.end!)) return false;
      }

      final rPartyId = '${r['party_id'] ?? r['supplier_id'] ?? r['customer_id'] ?? ''}';
      final rPartyName = '${r['party_name'] ?? r['supplier_name'] ?? r['customer_name'] ?? ''}'.toLowerCase();
      if (_selectedPartyId.isNotEmpty && _selectedPartyId != 'walking') {
        final selParty = PartnerFinanceService.parties
            .where((p) => p.id == _selectedPartyId)
            .firstOrNull;
        if (selParty != null) {
          final matchId = rPartyId == selParty.id;
          final matchName = rPartyName.contains(selParty.name.trim().toLowerCase());
          if (!matchId && !matchName) return false;
        }
      }

      if (q.isNotEmpty) {
        final rNote = '${r['reason'] ?? r['note'] ?? ''}'.toLowerCase();
        final rProd = '${r['product_name'] ?? ''}'.toLowerCase();
        final rId = '${r['id'] ?? ''}'.toLowerCase();
        if (!rPartyName.contains(q) &&
            !rNote.contains(q) &&
            !rProd.contains(q) &&
            !rId.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    double totalReturnQty = 0;
    double totalReturnAmount = 0;
    if (apiReturns.isNotEmpty) {
      for (final r in apiReturns) {
        final qty = double.tryParse('${r['qty'] ?? r['quantity'] ?? 1}') ?? 1;
        final rate = double.tryParse('${r['rate'] ?? r['price'] ?? 0}') ?? 0;
        final amt = double.tryParse('${r['amount'] ?? r['total'] ?? ''}') ?? (qty * rate);
        totalReturnQty += qty > 0 ? qty : 1;
        totalReturnAmount += amt;
      }
    } else {
      totalReturnQty = returnHistory.length.toDouble();
      totalReturnAmount = returnHistory.fold(0.0, (s, t) => s + t.amount);
    }
    final String totalReturnQtyStr = totalReturnQty == totalReturnQty.roundToDouble()
        ? PartnerFinanceService.toBn(totalReturnQty.round())
        : PartnerFinanceService.toBn(totalReturnQty);

    final purchaseHistory = PartnerFinanceService.transactions.where((t) {
      if (t.id.startsWith('RET-')) return false;
      final isPurchase = t.id.startsWith('PUR') ||
          t.note.contains('ক্রয়') ||
          t.note.contains('ক্রয়') ||
          t.customerName.contains('ক্রয়') ||
          t.customerName.contains('ক্রয়') ||
          t.note.toLowerCase().contains('purchase');
      if (!isPurchase) return false;
      if (widget.isPurchaseReturn && _selectedPartyId.isNotEmpty) {
        final selParty = PartnerFinanceService.parties
            .where((p) => p.id == _selectedPartyId)
            .firstOrNull;
        if (selParty != null) {
          final matchId = t.partyId == selParty.id;
          final matchName = t.customerName
              .toLowerCase()
              .contains(selParty.name.trim().toLowerCase());
          if (!matchId && !matchName) return false;
        }
      }
      if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
      if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
      if (q.isNotEmpty) {
        final hit = t.id.toLowerCase().contains(q) ||
            t.customerName.toLowerCase().contains(q) ||
            t.note.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final String defaultPartyVal = widget.isPurchaseReturn ? '' : 'walking';
    final bool hasSelectedInList =
        matchingParties.any((p) => p.id == _selectedPartyId);
    final String dropdownValue =
        hasSelectedInList ? _selectedPartyId : defaultPartyVal;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isPurchaseReturn ? 'ক্রয় ফেরত' : 'বিক্রয় ফেরত',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
            onPressed: () => _exportReturns(
              returnHistory: returnHistory,
              salesHistory: salesHistory,
              purchaseHistory: purchaseHistory,
              isExcel: false,
            ),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
            onPressed: () => _exportReturns(
              returnHistory: returnHistory,
              salesHistory: salesHistory,
              purchaseHistory: purchaseHistory,
              isExcel: true,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── 4-Option Tabs (দিন | মাস | বছর | কাস্টম) + Return Dashboard + Search + Party Dropdown ──
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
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
                                _datePreset = key;
                                _anchor = DateTime.now();
                              });
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                vertical: 8, horizontal: 3),
                            decoration: BoxDecoration(
                              color: _datePreset == key
                                  ? PartnerTheme.primaryBlue
                                  : cardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _datePreset == key
                                    ? PartnerTheme.primaryBlue
                                    : borderCol,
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
                                    color: _datePreset == key
                                        ? Colors.white
                                        : PartnerTheme.brandOrange,
                                  ),
                                  const SizedBox(width: 2),
                                ],
                                Flexible(
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _datePreset == key
                                          ? Colors.white
                                          : null,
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
                const SizedBox(height: 10),
                // ── Return Summary Dashboard (মোট ফেরত পণ্য & মোট ফেরত মূল্য) ──
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: widget.isPurchaseReturn
                          ? const [Color(0xFF0A3D7A), Color(0xFF1D4ED8)]
                          : const [Color(0xFFC2410C), Color(0xFFEA580C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.18),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.assignment_return_rounded,
                                size: 17,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'মোট ফেরত পণ্য',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Colors.white70,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$totalReturnQtyStr টি',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 32,
                        color: Colors.white24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.payments_outlined,
                                size: 17,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'মোট ফেরত মূল্য',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Colors.white70,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    PartnerFinanceService.formatTaka(totalReturnAmount),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: widget.isPurchaseReturn
                        ? 'সাপ্লায়ারের নাম, মোবাইল বা ভাউচার আইডি খুঁজুন...'
                        : 'ক্রেতার নাম, মোবাইল বা ভাউচার আইডি খুঁজুন...',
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
                        borderRadius: BorderRadius.circular(14)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                ),
                // Clean Party Dropdown (Customer / Supplier selector)
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: dropdownValue,
                  isExpanded: true,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: cardBg,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    prefixIcon: Icon(
                      widget.isPurchaseReturn
                          ? Icons.local_shipping_outlined
                          : Icons.person_outline_rounded,
                      size: 18,
                      color: accentColor,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                  items: [
                    DropdownMenuItem<String>(
                      value: defaultPartyVal,
                      child: Text(
                        widget.isPurchaseReturn
                            ? 'সব সাপ্লায়ার'
                            : 'সব ক্রেতা / সাধারণ ক্রেতা',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...matchingParties.map(
                      (party) => DropdownMenuItem<String>(
                        value: party.id,
                        child: Text(
                          party.phone.trim().isNotEmpty
                              ? '${party.name} (${party.phone})'
                              : party.name,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _selectedPartyId = val);
                  },
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
              children: [
                if (!widget.isPurchaseReturn) ...[
                  // ── Sales History (বিক্রির হিস্ট্রি) for Sale Return ───────
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'বিক্রির হিস্ট্রি (ফেরতের জন্য বিল নির্বাচন করুন)',
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: PartnerTheme.primaryBlue),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${PartnerFinanceService.toBn(salesHistory.length)}টি বিক্রি',
                          style: TextStyle(fontSize: 11, color: mutedCol, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  if (salesHistory.isEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.receipt_long_outlined,
                                size: 32, color: mutedCol.withValues(alpha: 0.5)),
                            const SizedBox(height: 8),
                            Text(
                              'এই সময়কালে কোনো বিক্রির হিস্ট্রি পাওয়া যায়নি',
                              style: TextStyle(fontSize: 12, color: mutedCol),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...salesHistory.map((inv) {
                      final itemSummary = inv.items.isEmpty
                          ? 'পণ্য তালিকা নেই'
                          : inv.items
                              .map((it) {
                                final nm = (it['name'] ?? it['productName'] ?? 'পণ্য').toString();
                                final qty = double.tryParse((it['qty'] ?? it['quantity'] ?? 1).toString()) ?? 1;
                                final qStr = PartnerFinanceService.toBn(
                                    qty == qty.roundToDouble() ? qty.toInt() : qty);
                                return '$nm × $qStr';
                              })
                              .join(', ');
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderCol),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _openReturnFromInvoice(inv),
                          child: Padding(
                            padding: const EdgeInsets.all(13),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'ID: ${inv.invoiceNo}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: PartnerTheme.primaryBlue,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        PartnerFinanceService.formatBnDateTime(inv.date),
                                        style: TextStyle(fontSize: 10.5, color: mutedCol),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      PartnerFinanceService.formatTaka(inv.total),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: PartnerTheme.primaryBlue,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.person_outline_rounded,
                                        size: 15, color: PartnerTheme.brandOrange),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        '${inv.customerName.isEmpty ? 'সাধারণ ক্রেতা' : inv.customerName}${inv.customerPhone.isNotEmpty ? ' • ${inv.customerPhone}' : ''}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  itemSummary,
                                  style: TextStyle(fontSize: 11.5, color: mutedCol),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => InvoiceVoucherScreen(invoice: inv),
                                            ),
                                          );
                                        },
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: PartnerTheme.primaryBlue,
                                          side: const BorderSide(color: PartnerTheme.primaryBlue),
                                          padding: const EdgeInsets.symmetric(vertical: 7),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        icon: const Icon(Icons.receipt_long_rounded, size: 15),
                                        label: const Text(
                                          'ভাউচার দেখুন',
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () => _openReturnFromInvoice(inv),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: PartnerTheme.brandOrange,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(vertical: 7),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        icon: const Icon(Icons.assignment_return_outlined, size: 15),
                                        label: const Text(
                                          'ফেরত / এক্সচেঞ্জ',
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ] else ...[
                  // ── Purchase History (ক্রয়ের হিস্ট্রি — same model as Sales Return) ──
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'ক্রয়ের হিস্ট্রি (ফেরতের জন্য বিল নির্বাচন করুন)',
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: PartnerTheme.primaryBlue),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${PartnerFinanceService.toBn(purchaseHistory.length)}টি ক্রয়',
                          style: TextStyle(fontSize: 11, color: mutedCol, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  if (purchaseHistory.isEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Center(
                        child: Text(
                          'এই সময়কালে কোনো ক্রয়ের হিস্ট্রি পাওয়া যায়নি',
                          style: TextStyle(fontSize: 12, color: mutedCol),
                        ),
                      ),
                    )
                  else
                    ...purchaseHistory.map((tx) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderCol),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _openReturnFromPurchase(tx),
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          'ID: ${tx.id}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: PartnerTheme.primaryBlue,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          PartnerFinanceService.formatBnDateTime(tx.timestamp),
                                          style: TextStyle(fontSize: 10.5, color: mutedCol),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        PartnerFinanceService.formatTaka(tx.amount),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: PartnerTheme.primaryBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(Icons.local_shipping_outlined,
                                          size: 15, color: PartnerTheme.primaryBlue),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          tx.customerName,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      ElevatedButton.icon(
                                        onPressed: () => _openReturnFromPurchase(tx),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: PartnerTheme.primaryBlue,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          minimumSize: const Size(0, 32),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        icon: const Icon(Icons.assignment_return_outlined, size: 14),
                                        label: const Text(
                                          'ফেরত / এক্সচেঞ্জ',
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (tx.note.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      tx.note,
                                      style: TextStyle(fontSize: 11.5, color: mutedCol),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        )),

                  const SizedBox(height: 12),
                  // ── Direct Product Picker Fallback ────────────────────────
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
                            'সরাসরি পণ্য নির্বাচন করুন',
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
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
                ],

                const SizedBox(height: 18),

                // ── Return history header ────────────────────────────────
                Row(
                  children: [
                    Text(
                      widget.isPurchaseReturn ? 'ক্রয় ফেরতের ইতিহাস' : 'বিক্রয় ফেরতের ইতিহাস',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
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
                            fontWeight: FontWeight.w600,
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
                                          fontWeight: FontWeight.w600),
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
                                  fontWeight: FontWeight.w700,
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
                          fontSize: 13.5, fontWeight: FontWeight.w600),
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
                                fontWeight: FontWeight.w700,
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
  String? _selectedAccountId;
  String? _exchangeProdId;
  bool _saving = false;

  String get _settlementAccountType {
    if (_settlementMode == 'ব্যাংক') return 'bank';
    if (_settlementMode == 'বিকাশ/নগদ') return 'mfs';
    if (_settlementMode == 'ক্যাশ') return 'cash';
    return 'due';
  }

  List<dynamic> _accountsForCurrentMode() {
    final t = _settlementAccountType;
    if (t == 'due') return const [];
    return PartnerFinanceService.accounts.where((a) => a.type == t).toList();
  }

  void _syncSelectedAccountForMode() {
    final list = _accountsForCurrentMode();
    if (list.isEmpty) {
      _selectedAccountId = null;
    } else if (!list.any((a) => a.id == _selectedAccountId)) {
      _selectedAccountId = list.first.id as String?;
    }
  }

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
    _syncSelectedAccountForMode();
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

    _syncSelectedAccountForMode();
    if ((adjMode == 'bank' || adjMode == 'mfs') &&
        _accountsForCurrentMode().isNotEmpty &&
        (_selectedAccountId == null || _selectedAccountId!.isEmpty)) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            adjMode == 'bank'
                ? 'অনুগ্রহ করে ব্যাংক অ্যাকাউন্ট নির্বাচন করুন'
                : 'অনুগ্রহ করে বিকাশ/নগদ অ্যাকাউন্ট নাম্বার নির্বাচন করুন',
          ),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }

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
        accountId: adjMode == 'due' ? null : _selectedAccountId,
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
        accountId: adjMode == 'due' ? null : _selectedAccountId,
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
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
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
                                  fontSize: 15, fontWeight: FontWeight.w600),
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
                              fontWeight: FontWeight.w700,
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
                        fontWeight: FontWeight.w600,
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
                    final modeAccounts = _accountsForCurrentMode();
                    final currentCashBal = PartnerFinanceService.cashBalance;
                    final netDelta = _isExchange
                        ? (_exTotal - _retTotal).abs()
                        : _retTotal;
                    final isCashOut = !widget.isPurchaseReturn;

                    final selectedAcc = modeAccounts
                        .where((a) => a.id == _selectedAccountId)
                        .firstOrNull ?? (modeAccounts.isNotEmpty ? modeAccounts.first : null);
                    final double selectedBal = validMode == 'ক্যাশ'
                        ? currentCashBal
                        : ((selectedAcc?.balance as double?) ??
                            (validMode == 'ব্যাংক'
                                ? PartnerFinanceService.bankBalance
                                : PartnerFinanceService.mfsBalance));
                    final double projectedBal =
                        isCashOut ? (selectedBal - netDelta) : (selectedBal + netDelta);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          key: ValueKey('settle_${_selectedPartyId}_$validMode'),
                          initialValue: validMode,
                          isExpanded: true,
                          decoration: _inputDec('সমন্বয়ের মাধ্যম',
                              Icons.payments_outlined, isDark, borderCol),
                          items: opts
                              .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _settlementMode = v;
                                _syncSelectedAccountForMode();
                              });
                            }
                          },
                        ),
                        if (validMode == 'ব্যাংক' || validMode == 'বিকাশ/নগদ') ...[
                          const SizedBox(height: 10),
                          if (modeAccounts.isNotEmpty)
                            DropdownButtonFormField<String>(
                              key: ValueKey('acc_${validMode}_${selectedAcc?.id}'),
                              initialValue: selectedAcc?.id as String?,
                              isExpanded: true,
                              decoration: _inputDec(
                                validMode == 'ব্যাংক'
                                    ? 'ব্যাংক অ্যাকাউন্ট নির্বাচন করুন'
                                    : 'বিকাশ/নগদ নাম্বার নির্বাচন করুন',
                                validMode == 'ব্যাংক'
                                    ? Icons.account_balance_outlined
                                    : Icons.phone_android_rounded,
                                isDark,
                                borderCol,
                              ),
                              items: modeAccounts.map((acc) {
                                final numStr = (acc.accountNumber != null &&
                                        '${acc.accountNumber}'.trim().isNotEmpty)
                                    ? ' (${acc.accountNumber})'
                                    : '';
                                final balStr = PartnerFinanceService.formatTaka(
                                    (acc.balance as double?) ?? 0);
                                return DropdownMenuItem<String>(
                                  value: acc.id as String,
                                  child: Text(
                                    '${acc.name}$numStr • $balStr',
                                    style: const TextStyle(fontSize: 12.5),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _selectedAccountId = v);
                                }
                              },
                            )
                          else
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: PartnerTheme.brandOrange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: PartnerTheme.brandOrange.withValues(alpha: 0.35)),
                              ),
                              child: Text(
                                validMode == 'ব্যাংক'
                                    ? 'কোনো ব্যাংক অ্যাকাউন্ট যুক্ত নেই — অ্যাকাউন্ট পেজ থেকে যুক্ত করুন।'
                                    : 'কোনো বিকাশ/নগদ নাম্বার যুক্ত নেই — অ্যাকাউন্ট পেজ থেকে যুক্ত করুন।',
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: PartnerTheme.brandOrange,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                        ],
                        if (validMode != 'বাকি সমন্বয়') ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: PartnerTheme.primaryBlue.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: PartnerTheme.primaryBlue.withValues(alpha: 0.25)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      validMode == 'ক্যাশ'
                                          ? Icons.account_balance_wallet_outlined
                                          : (validMode == 'ব্যাংক'
                                              ? Icons.account_balance_outlined
                                              : Icons.phone_android_rounded),
                                      size: 16,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        validMode == 'ক্যাশ'
                                            ? 'বর্তমান ক্যাশ ব্যালেন্স'
                                            : 'নির্বাচিত অ্যাকাউন্ট ব্যালেন্স',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      PartnerFinanceService.formatTaka(selectedBal),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: PartnerTheme.primaryBlue,
                                      ),
                                    ),
                                  ],
                                ),
                                if (netDelta > 0) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          isCashOut
                                              ? 'ফেরতের পর অবশিষ্ট ব্যালেন্স (-${PartnerFinanceService.formatTaka(netDelta)})'
                                              : 'ফেরতের পর নতুন ব্যালেন্স (+${PartnerFinanceService.formatTaka(netDelta)})',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isCashOut
                                                ? PartnerTheme.dangerRose
                                                : PartnerTheme.primaryEmerald,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        PartnerFinanceService.formatTaka(projectedBal),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: isCashOut
                                              ? PartnerTheme.dangerRose
                                              : PartnerTheme.primaryEmerald,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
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
                      fontSize: 14, fontWeight: FontWeight.w600),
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
