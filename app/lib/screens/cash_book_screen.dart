import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'invoice_voucher_screen.dart';

class CashBookScreen extends StatefulWidget {
  const CashBookScreen({super.key});

  @override
  State<CashBookScreen> createState() => _CashBookScreenState();
}

class _CashBookScreenState extends State<CashBookScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _filter = 'all'; // 'all', 'in', 'out'
  String _categoryFilter = 'সব ক্যাটাগরি';
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matchesSearch(LedgerTransaction t) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (t.customerName.toLowerCase().contains(q) ||
        t.id.toLowerCase().contains(q) ||
        t.note.toLowerCase().contains(q)) {
      return true;
    }
    // Check linked party phone / name
    if (t.partyId != null && t.partyId!.isNotEmpty) {
      final idx = PartnerFinanceService.parties.indexWhere((p) => p.id == t.partyId);
      if (idx != -1) {
        final p = PartnerFinanceService.parties[idx];
        if (p.phone.toLowerCase().contains(q) || p.name.toLowerCase().contains(q)) {
          return true;
        }
      }
    }
    // Check matching party by name if partyId wasn't set
    for (final p in PartnerFinanceService.parties) {
      if (t.customerName.toLowerCase().contains(p.name.toLowerCase()) &&
          p.phone.toLowerCase().contains(q)) {
        return true;
      }
    }
    // Check matching POS invoice number or customer phone
    for (final inv in PartnerFinanceService.invoices) {
      final linked = t.note.contains(inv.invoiceNo) ||
          (inv.customerName == t.customerName &&
              (inv.total - t.amount).abs() < 1.0 &&
              inv.date.difference(t.timestamp).inMinutes.abs() < 15);
      if (linked &&
          (inv.invoiceNo.toLowerCase().contains(q) ||
              inv.customerPhone.toLowerCase().contains(q) ||
              inv.customerName.toLowerCase().contains(q))) {
        return true;
      }
    }
    return false;
  }

  static const List<String> _categoryOptions = [
    'সব ক্যাটাগরি',
    'বিক্রয় / আয়',
    'পণ্য ক্রয়',
    'দোকান খরচ',
    'ফেরত (রিটার্ন)',
    'ফান্ড ট্রান্সফার',
    'মালিকের উত্তোলন',
  ];

  bool _matchesCategory(LedgerTransaction t) {
    switch (_categoryFilter) {
      case 'বিক্রয় / আয়':
        return t.type == TransactionType.cashIn && !t.id.startsWith('TRF-');
      case 'পণ্য ক্রয়':
        return t.id.startsWith('PO-') || t.customerName.startsWith('ক্রয়') || t.note.contains('ক্রয়');
      case 'দোকান খরচ':
        return t.type == TransactionType.dueOut &&
            !t.id.startsWith('PO-') &&
            !t.id.startsWith('TRF-') &&
            !t.id.startsWith('RET-') &&
            !t.customerName.startsWith('ক্রয়');
      case 'ফেরত (রিটার্ন)':
        return t.id.startsWith('RET-');
      case 'ফান্ড ট্রান্সফার':
        return t.id.startsWith('TRF-');
      case 'মালিকের উত্তোলন':
        return t.type == TransactionType.drawings;
      default:
        return true;
    }
  }

  bool _matchesDateRange(LedgerTransaction t) {
    if (_dateRange == null) return true;
    final start = DateTime(_dateRange!.start.year, _dateRange!.start.month, _dateRange!.start.day);
    final end = DateTime(_dateRange!.end.year, _dateRange!.end.month, _dateRange!.end.day, 23, 59, 59, 999);
    return !t.timestamp.isBefore(start) && !t.timestamp.isAfter(end);
  }

  String _fmtShortDate(DateTime d) =>
      '${PartnerFinanceService.toBn(d.day).padLeft(2, '০')}/${PartnerFinanceService.toBn(d.month).padLeft(2, '০')}';

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now.add(const Duration(days: 1)),
      initialDateRange: _dateRange ?? DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
      helpText: 'তারিখ থেকে তারিখ বাছুন',
      confirmText: 'ফিল্টার',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() => _dateRange = picked);
    }
  }

  void _exportPdf(List<LedgerTransaction> list, double totalIn, double totalOut) {
    final dateText = _dateRange == null
        ? 'সব তারিখ'
        : '${_fmtShortDate(_dateRange!.start)} - ${_fmtShortDate(_dateRange!.end)}';
    final buf = StringBuffer();
    buf.writeln('দৈনিক লেনদেন রিপোর্ট (${PartnerFinanceService.activeOutletName})');
    buf.writeln('ক্যাটাগরি: $_categoryFilter • তারিখ: $dateText');
    buf.writeln('মোট এন্ট্রি: ${PartnerFinanceService.toBn(list.length)}টি');
    buf.writeln('মোট প্রাপ্তি (+): ${PartnerFinanceService.formatTaka(totalIn)}');
    buf.writeln('মোট প্রদান (-): ${PartnerFinanceService.formatTaka(totalOut)}');
    Clipboard.setData(ClipboardData(text: buf.toString()));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('রিপোর্ট টেক্সট কপি হয়েছে — PDF-এর API এখনো আসেনি (API pending)'),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  void _openTransactionVoucher(LedgerTransaction t) {
    // 1. Try matching an existing full POS sale invoice
    BusinessSaleInvoice? matched;
    for (final inv in PartnerFinanceService.invoices) {
      if (t.note.contains(inv.invoiceNo) ||
          (inv.customerName == t.customerName &&
              (inv.total - t.amount).abs() < 1.0 &&
              inv.date.difference(t.timestamp).inMinutes.abs() < 15)) {
        matched = inv;
        break;
      }
    }

    // 2. Otherwise build a clean voucher from the transaction (parsing comma-separated items if present)
    if (matched == null) {
      final rawItems = <Map<String, dynamic>>[];
      if (t.note.contains('(') && t.note.contains(')')) {
        final parts = t.note.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
        final perPrice = parts.isNotEmpty ? (t.amount / parts.length) : t.amount;
        for (final part in parts) {
          rawItems.add({'name': part, 'price': perPrice, 'qty': 1.0});
        }
      }
      if (rawItems.isEmpty) {
        rawItems.add({'name': t.note.isNotEmpty ? t.note : t.customerName, 'price': t.amount, 'qty': 1.0});
      }
      matched = BusinessSaleInvoice(
        invoiceNo: t.id.length > 8 ? t.id.substring(t.id.length - 6) : t.id,
        customerName: t.customerName,
        customerPhone: '',
        items: rawItems,
        subtotal: t.amount,
        discount: 0,
        deliveryCharge: 0,
        total: t.amount,
        paidAmount: t.amount,
        dueAmount: 0,
        paymentMethod: PartnerFinanceService.accountTypeLabel(t.accountType),
        date: t.timestamp,
      );
    }

    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => InvoiceVoucherScreen(invoice: matched!)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final scoped = PartnerFinanceService.transactions
        .where(_matchesCategory)
        .where(_matchesDateRange)
        .where(_matchesSearch)
        .toList();

    final totalCashIn = scoped
        .where((t) => t.type == TransactionType.cashIn)
        .fold(0.0, (s, t) => s + t.amount);
    final totalCashOut = scoped
        .where((t) => t.type != TransactionType.cashIn)
        .fold(0.0, (s, t) => s + t.amount);

    final transactions = _filter == 'in'
        ? scoped.where((t) => t.type == TransactionType.cashIn).toList()
        : _filter == 'out'
            ? scoped.where((t) => t.type != TransactionType.cashIn).toList()
            : scoped;

    final visibleTotal = transactions.fold(0.0, (s, t) => s + t.amount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('দৈনিক লেনদেন', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              onPressed: () => _exportPdf(transactions, totalCashIn, totalCashOut),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 17, color: PartnerTheme.dangerRose),
              label: const Text('PDF', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: PartnerTheme.dangerRose)),
              style: TextButton.styleFrom(
                backgroundColor: PartnerTheme.dangerRose.withValues(alpha: 0.1),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 0. Search Bar (ক্রেতার নাম, ফোন নম্বর বা ইনভয়েস নম্বর দিয়ে খুঁজুন)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              decoration: InputDecoration(
                hintText: 'ক্রেতার নাম, ফোন নম্বর বা ইনভয়েস খুঁজুন...',
                hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                prefixIcon: const Icon(Icons.search_rounded, size: 19, color: PartnerTheme.primaryBlue),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: cardBg,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderCol)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderCol)),
              ),
            ),
          ),
          // 1. Category Dropdown + Date Range Picker Row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('cb_cat_$_categoryFilter'),
                    initialValue: _categoryFilter,
                    isExpanded: true,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.filter_list_rounded, size: 18),
                      filled: true,
                      fillColor: cardBg,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderCol)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderCol)),
                    ),
                    items: _categoryOptions
                        .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _categoryFilter = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: InkWell(
                    onTap: _pickDateRange,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                      decoration: BoxDecoration(
                        color: _dateRange != null ? PartnerTheme.primaryBlue.withValues(alpha: 0.1) : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _dateRange != null ? PartnerTheme.primaryBlue : borderCol),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.date_range_rounded,
                            size: 16,
                            color: _dateRange != null ? PartnerTheme.primaryBlue : mutedCol,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _dateRange == null
                                  ? 'তারিখ বাছুন'
                                  : '${_fmtShortDate(_dateRange!.start)}-${_fmtShortDate(_dateRange!.end)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: _dateRange != null ? PartnerTheme.primaryBlue : null,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_dateRange != null)
                            InkWell(
                              onTap: () => setState(() => _dateRange = null),
                              child: const Icon(Icons.close_rounded, size: 15, color: PartnerTheme.primaryBlue),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Summary Card (Cash In / Cash Out tap-to-filter + Filtered Count & Total)
          Card(
            margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(() {
                            _filter = _filter == 'in' ? 'all' : 'in';
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                            decoration: BoxDecoration(
                              color: _filter == 'in'
                                  ? PartnerTheme.primaryEmerald.withValues(alpha: 0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: _filter == 'in'
                                  ? Border.all(color: PartnerTheme.primaryEmerald.withValues(alpha: 0.45))
                                  : null,
                            ),
                            child: Column(
                              children: [
                                const Text('মোট নগদ প্রাপ্তি (+)', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(totalCashIn),
                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: PartnerTheme.primaryEmerald),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(height: 36, width: 1, color: borderCol),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(() {
                            _filter = _filter == 'out' ? 'all' : 'out';
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                            decoration: BoxDecoration(
                              color: _filter == 'out'
                                  ? PartnerTheme.dangerRose.withValues(alpha: 0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: _filter == 'out'
                                  ? Border.all(color: PartnerTheme.dangerRose.withValues(alpha: 0.45))
                                  : null,
                            ),
                            child: Column(
                              children: [
                                const Text('মোট নগদ প্রদান (-)', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(totalCashOut),
                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: PartnerTheme.dangerRose),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 14, color: borderCol),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$_categoryFilter (${PartnerFinanceService.toBn(transactions.length)}টি)',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mutedCol),
                      ),
                      Text(
                        'মোট: ${PartnerFinanceService.formatTaka(visibleTotal)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: PartnerTheme.primaryBlue),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 3. Transactions List
          Expanded(
            child: transactions.isEmpty
                ? Center(
                    child: Text('এই ফিল্টারে কোনো লেনদেন পাওয়া যায়নি', style: TextStyle(fontSize: 13, color: mutedCol)),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
                    itemCount: transactions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final t = transactions[index];
                      final isCashIn = t.type == TransactionType.cashIn;
                      return Card(
                        child: InkWell(
                          onTap: () => _openTransactionVoucher(t),
                          borderRadius: BorderRadius.circular(18),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: (isCashIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose).withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isCashIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                                    size: 16,
                                    color: isCashIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(t.customerName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13), overflow: TextOverflow.ellipsis),
                                      Text(
                                        '${t.note} • ${PartnerFinanceService.formatBnDateTime(t.timestamp)}',
                                        style: TextStyle(fontSize: 10.5, color: mutedCol),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${isCashIn ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: isCashIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                                      ),
                                    ),
                                    Text('ভাউচার ›', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: mutedCol)),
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
    );
  }
}
