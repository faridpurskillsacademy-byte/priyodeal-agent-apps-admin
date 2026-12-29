import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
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
      final idx = PartnerFinanceService.parties.indexWhere(
        (p) => p.id == t.partyId,
      );
      if (idx != -1) {
        final p = PartnerFinanceService.parties[idx];
        if (p.phone.toLowerCase().contains(q) ||
            p.name.toLowerCase().contains(q)) {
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
      final linked =
          t.note.contains(inv.invoiceNo) ||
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

  static const List<String> _businessCategoryOptions = [
    'সব ক্যাটাগরি',
    'ক্রয়',
    'বিক্রয়',
    'খরচ',
    'ক্রয় ফেরত',
    'বিক্রয় ফেরত',
    'ফান্ড ট্রান্সফার',
    'মালিকের উত্তোলন',
    'অন্যান্য',
  ];

  List<String> get _categoryOptions {
    if (!AuthService.isPersonalAccount) return _businessCategoryOptions;
    final dynamicCats = <String>{};
    for (final t in PartnerFinanceService.transactions) {
      final c = t.category.trim();
      if (c.isNotEmpty) dynamicCats.add(c);
    }
    return [
      'সব ক্যাটাগরি',
      'আয়',
      'খরচ / ব্যয়',
      'দেনা-পাওনা',
      'ফান্ড ট্রান্সফার',
      ...dynamicCats.where(
        (c) =>
            c != 'আয়' &&
            c != 'খরচ / ব্যয়' &&
            c != 'দেনা-পাওনা' &&
            c != 'ফান্ড ট্রান্সফার',
      ),
    ];
  }

  bool _isPurchaseReturn(LedgerTransaction t) {
    final text = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return (t.id.startsWith('RET-') ||
            text.contains('ফেরত') ||
            text.contains('return')) &&
        (text.contains('ক্রয়') ||
            text.contains('ক্রয়') ||
            text.contains('সাপ্লায়ার') ||
            text.contains('purchase'));
  }

  bool _isSaleReturn(LedgerTransaction t) {
    final text = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return (t.id.startsWith('RET-') ||
            text.contains('ফেরত') ||
            text.contains('return')) &&
        !_isPurchaseReturn(t);
  }

  bool _isTransfer(LedgerTransaction t) {
    final text = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return t.id.startsWith('TRF-') ||
        text.contains('ট্রান্সফার') ||
        text.contains('transfer');
  }

  bool _isDrawings(LedgerTransaction t) => t.type == TransactionType.drawings;

  bool _isPurchase(LedgerTransaction t) {
    if (_isPurchaseReturn(t) || _isTransfer(t) || _isDrawings(t)) return false;
    final text = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return t.id.startsWith('PO-') ||
        text.contains('ক্রয়') ||
        text.contains('ক্রয়') ||
        text.contains('সাপ্লায়ার') ||
        text.contains('purchase');
  }

  bool _isSale(LedgerTransaction t) {
    if (_isSaleReturn(t) ||
        _isPurchaseReturn(t) ||
        _isTransfer(t) ||
        _isDrawings(t))
      return false;
    final text = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return t.type == TransactionType.cashIn &&
        (text.contains('বিক্র') ||
            text.contains('sale') ||
            text.contains('pos') ||
            t.id.startsWith('INV-'));
  }

  bool _isExpense(LedgerTransaction t) {
    if (_isPurchase(t) ||
        _isPurchaseReturn(t) ||
        _isSaleReturn(t) ||
        _isTransfer(t) ||
        _isDrawings(t)) {
      return false;
    }
    return t.type == TransactionType.dueOut;
  }

  bool _isDenaPawna(LedgerTransaction t) {
    final text = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return text.contains('দেনা') ||
        text.contains('পাওনা') ||
        text.contains('বাকি') ||
        text.contains('পরিশোধ') ||
        text.contains('আদায়') ||
        text.contains('due');
  }

  bool _matchesCategory(LedgerTransaction t) {
    if (_categoryFilter == 'সব ক্যাটাগরি') return true;
    switch (_categoryFilter) {
      case 'আয়':
        return t.type == TransactionType.cashIn && !_isTransfer(t);
      case 'খরচ / ব্যয়':
        return t.type == TransactionType.dueOut &&
            !_isTransfer(t) &&
            !_isDenaPawna(t);
      case 'দেনা-পাওনা':
        return _isDenaPawna(t);
      case 'ক্রয়':
        return _isPurchase(t);
      case 'বিক্রয়':
        return _isSale(t);
      case 'খরচ':
        return _isExpense(t);
      case 'ক্রয় ফেরত':
        return _isPurchaseReturn(t);
      case 'বিক্রয় ফেরত':
        return _isSaleReturn(t);
      case 'ফান্ড ট্রান্সফার':
        return _isTransfer(t);
      case 'মালিকের উত্তোলন':
        return _isDrawings(t);
      case 'অন্যান্য':
        return !_isPurchase(t) &&
            !_isSale(t) &&
            !_isExpense(t) &&
            !_isPurchaseReturn(t) &&
            !_isSaleReturn(t) &&
            !_isTransfer(t) &&
            !_isDrawings(t);
      default:
        final needle = _categoryFilter.toLowerCase();
        return t.category.toLowerCase() == needle ||
            t.category.toLowerCase().contains(needle) ||
            t.customerName.toLowerCase().contains(needle) ||
            t.note.toLowerCase().contains(needle);
    }
  }

  bool _matchesDateRange(LedgerTransaction t) {
    if (_dateRange == null) return true;
    final start = DateTime(
      _dateRange!.start.year,
      _dateRange!.start.month,
      _dateRange!.start.day,
    );
    final end = DateTime(
      _dateRange!.end.year,
      _dateRange!.end.month,
      _dateRange!.end.day,
      23,
      59,
      59,
      999,
    );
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
      initialDateRange:
          _dateRange ??
          DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
      helpText: 'তারিখ থেকে তারিখ বাছুন',
      confirmText: 'ফিল্টার',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() => _dateRange = picked);
    }
  }

  Future<void> _export(
    List<LedgerTransaction> list,
    double totalIn,
    double totalOut, {
    required bool isExcel,
  }) async {
    final dateText = _dateRange == null
        ? 'সব তারিখ'
        : '${_fmtShortDate(_dateRange!.start)} - ${_fmtShortDate(_dateRange!.end)}';
    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title:
            'দৈনিক লেনদেন রিপোর্ট (${PartnerFinanceService.activeOutletName})',
        subtitle:
            'ক্যাটাগরি: $_categoryFilter • তারিখ: $dateText • মোট এন্ট্রি: ${list.length}টি',
        list: list,
        totalIn: totalIn,
        totalOut: totalOut,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ফাইল তৈরি করা যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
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
      // One honest line from the cashbook entry itself (no invented
      // per-item price splits).
      final rawItems = <Map<String, dynamic>>[
        {
          'name': t.category.isNotEmpty ? t.category : t.customerName,
          'price': t.amount,
          'qty': 1.0,
        },
      ];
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
      MaterialPageRoute(
        builder: (_) => InvoiceVoucherScreen(invoice: matched!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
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
        title: const Text(
          'দৈনিক লেনদেন',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          PopupMenuButton<bool>(
            tooltip: 'ডাউনলোড',
            icon: const Icon(Icons.download_rounded),
            onSelected: (isExcel) => _export(
              transactions,
              totalCashIn,
              totalCashOut,
              isExcel: isExcel,
            ),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: false,
                child: ListTile(
                  leading: Icon(
                    Icons.picture_as_pdf_outlined,
                    color: PartnerTheme.dangerRose,
                  ),
                  title: Text('PDF ডাউনলোড'),
                ),
              ),
              PopupMenuItem(
                value: true,
                child: ListTile(
                  leading: Icon(
                    Icons.table_chart_outlined,
                    color: PartnerTheme.primaryEmerald,
                  ),
                  title: Text('Excel ডাউনলোড'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 0. Unified Single-Line Row: Search Bar + Category Icon + Date Picker Icon
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'ক্রেতার নাম, ফোন বা ইনভয়েস...',
                          hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 19,
                            color: PartnerTheme.primaryBlue,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: cardBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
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
                    // Category Filter Icon Button
                    PopupMenuButton<String>(
                      tooltip: 'ক্যাটাগরি ফিল্টার',
                      initialValue: _categoryFilter,
                      onSelected: (v) => setState(() => _categoryFilter = v),
                      itemBuilder: (_) => _categoryOptions
                          .map(
                            (c) => PopupMenuItem<String>(
                              value: c,
                              child: Row(
                                children: [
                                  Icon(
                                    c == _categoryFilter
                                        ? Icons.check_circle_rounded
                                        : Icons.circle_outlined,
                                    size: 16,
                                    color: c == _categoryFilter
                                        ? PartnerTheme.primaryBlue
                                        : mutedCol,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    c,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: c == _categoryFilter
                                          ? FontWeight.w600
                                          : FontWeight.w600,
                                      color: c == _categoryFilter
                                          ? PartnerTheme.primaryBlue
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _categoryFilter != 'সব ক্যাটাগরি'
                              ? PartnerTheme.primaryBlue.withValues(alpha: 0.12)
                              : cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _categoryFilter != 'সব ক্যাটাগরি'
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Icon(
                          Icons.filter_list_rounded,
                          size: 20,
                          color: _categoryFilter != 'সব ক্যাটাগরি'
                              ? PartnerTheme.primaryBlue
                              : mutedCol,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Date Picker Icon Button
                    InkWell(
                      onTap: _pickDateRange,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _dateRange != null
                              ? PartnerTheme.primaryBlue.withValues(alpha: 0.12)
                              : cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _dateRange != null
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Icon(
                          Icons.date_range_rounded,
                          size: 20,
                          color: _dateRange != null
                              ? PartnerTheme.primaryBlue
                              : mutedCol,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_categoryFilter != 'সব ক্যাটাগরি' ||
                    _dateRange != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (_categoryFilter != 'সব ক্যাটাগরি')
                        InputChip(
                          label: Text(
                            _categoryFilter,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () =>
                              setState(() => _categoryFilter = 'সব ক্যাটাগরি'),
                        ),
                      if (_dateRange != null)
                        InputChip(
                          label: Text(
                            '${_fmtShortDate(_dateRange!.start)} - ${_fmtShortDate(_dateRange!.end)}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () => setState(() => _dateRange = null),
                        ),
                    ],
                  ),
                ],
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
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _filter == 'in'
                                  ? PartnerTheme.primaryEmerald.withValues(
                                      alpha: 0.1,
                                    )
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: _filter == 'in'
                                  ? Border.all(
                                      color: PartnerTheme.primaryEmerald
                                          .withValues(alpha: 0.45),
                                    )
                                  : null,
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'মোট নগদ প্রাপ্তি (+)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(totalCashIn),
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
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
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _filter == 'out'
                                  ? PartnerTheme.dangerRose.withValues(
                                      alpha: 0.1,
                                    )
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: _filter == 'out'
                                  ? Border.all(
                                      color: PartnerTheme.dangerRose.withValues(
                                        alpha: 0.45,
                                      ),
                                    )
                                  : null,
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'মোট নগদ প্রদান (-)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(
                                    totalCashOut,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.dangerRose,
                                  ),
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
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: mutedCol,
                        ),
                      ),
                      Text(
                        'মোট: ${PartnerFinanceService.formatTaka(visibleTotal)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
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
                    child: Text(
                      'এই ফিল্টারে কোনো লেনদেন পাওয়া যায়নি',
                      style: TextStyle(fontSize: 13, color: mutedCol),
                    ),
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
                                    color:
                                        (isCashIn
                                                ? PartnerTheme.primaryEmerald
                                                : PartnerTheme.dangerRose)
                                            .withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isCashIn
                                        ? Icons.south_west_rounded
                                        : Icons.north_east_rounded,
                                    size: 16,
                                    color: isCashIn
                                        ? PartnerTheme.primaryEmerald
                                        : PartnerTheme.dangerRose,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.customerName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${t.note} • ${PartnerFinanceService.formatBnDateTime(t.timestamp)}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: mutedCol,
                                        ),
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
                                        fontWeight: FontWeight.w700,
                                        color: isCashIn
                                            ? PartnerTheme.primaryEmerald
                                            : PartnerTheme.dangerRose,
                                      ),
                                    ),
                                    Text(
                                      'ভাউচার ›',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: mutedCol,
                                      ),
                                    ),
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
