import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import 'invoice_voucher_screen.dart';

/// "বেচার খাতা" (Sales Ledger) screen opened from Home "মোট বিক্রি" card.
/// Matches the clean blue date-stepper hero card, 5-tab period selector
/// (দিন / মাস / বছর / সব সময় / কাস্টম), search bar, and receipt card list.
class SalesLedgerScreen extends StatefulWidget {
  const SalesLedgerScreen({super.key});

  @override
  State<SalesLedgerScreen> createState() => _SalesLedgerScreenState();
}

class _SalesLedgerScreenState extends State<SalesLedgerScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _mode = 'month'; // day, month, year, all, custom
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;

  static const List<String> _bnMonths = [
    'জানুয়ারি',
    'ফেব্রুয়ারি',
    'মার্চ',
    'এপ্রিল',
    'মে',
    'জুন',
    'জুলাই',
    'আগস্ট',
    'সেপ্টেম্বর',
    'অক্টোবর',
    'নভেম্বর',
    'ডিসেম্বর',
  ];

  static const List<String> _enMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _bn2(int n) => PartnerFinanceService.toBn(n).padLeft(2, '০');

  String _fmtBnDayMonthYear(DateTime d) =>
      '${_bn2(d.day)} ${_bnMonths[d.month - 1]}, ${PartnerFinanceService.toBn(d.year % 100)}';

  String _fmtCardDateTime(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '$day ${_enMonths[d.month - 1]} ${d.year} | $hh:$mm';
  }

  String get _rangeHeaderText {
    switch (_mode) {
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
      if (_mode == 'day') {
        _anchor = _anchor.add(Duration(days: dir));
      } else if (_mode == 'month') {
        _anchor = DateTime(_anchor.year, _anchor.month + dir, 1);
      } else if (_mode == 'year') {
        _anchor = DateTime(_anchor.year + dir, 1, 1);
      }
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      initialDateRange: _customRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      confirmText: 'প্রয়োগ করুন',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _mode = 'custom';
      });
    }
  }

  bool _matchesPeriod(DateTime dt) {
    switch (_mode) {
      case 'day':
        return dt.year == _anchor.year &&
            dt.month == _anchor.month &&
            dt.day == _anchor.day;
      case 'month':
        return dt.year == _anchor.year && dt.month == _anchor.month;
      case 'year':
        return dt.year == _anchor.year;
      case 'custom':
        if (_customRange == null) return true;
        final s = DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day);
        final e = DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day, 23, 59, 59, 999);
        return !dt.isBefore(s) && !dt.isAfter(e);
      default:
        return true;
    }
  }

  bool _matchesSearch(BusinessSaleInvoice inv) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (inv.invoiceNo.toLowerCase().contains(q) ||
        inv.customerName.toLowerCase().contains(q) ||
        inv.customerPhone.toLowerCase().contains(q)) {
      return true;
    }
    for (final item in inv.items) {
      final name = (item['name'] ?? '').toString().toLowerCase();
      if (name.contains(q)) return true;
    }
    return false;
  }

  Future<void> _exportReport(
    List<BusinessSaleInvoice> list,
    double total, {
    required bool isExcel,
  }) async {
    final txs = list
        .map(
          (inv) => LedgerTransaction(
            id: inv.invoiceNo,
            customerName: inv.customerName,
            amount: inv.total,
            type: TransactionType.cashIn,
            note: 'রিসিপ্ট #${inv.invoiceNo} • ${inv.paymentMethod}',
            accountType: 'cash',
            branchName: PartnerFinanceService.activeOutletName,
            timestamp: inv.date,
            category: 'বিক্রয়',
          ),
        )
        .toList();
    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title: 'মোট বিক্রি (${PartnerFinanceService.activeOutletName})',
        subtitle: '$_rangeHeaderText • মোট বিল: ${list.length}টি',
        list: txs,
        totalIn: total,
        totalOut: 0,
      );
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE2E8F0);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final invoices = PartnerFinanceService.activeInvoices
        .where((inv) => _matchesPeriod(inv.date))
        .where(_matchesSearch)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final totalSales = invoices.fold(0.0, (s, inv) => s + inv.total);
    final canStep = _mode == 'day' || _mode == 'month' || _mode == 'year';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'মোট বিক্রি',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          PopupMenuButton<bool>(
            tooltip: 'রিপোর্ট ডাউনলোড',
            icon: const Icon(Icons.download_rounded),
            onSelected: (isExcel) =>
                _exportReport(invoices, totalSales, isExcel: isExcel),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: false,
                child: ListTile(
                  leading: Icon(Icons.picture_as_pdf_outlined,
                      color: PartnerTheme.dangerRose),
                  title: Text('PDF ডাউনলোড'),
                ),
              ),
              PopupMenuItem(
                value: true,
                child: ListTile(
                  leading: Icon(Icons.table_chart_outlined,
                      color: PartnerTheme.primaryEmerald),
                  title: Text('Excel ডাউনলোড'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Blue Hero Total Sales Card with < and > Date Stepper Arrows
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
              decoration: BoxDecoration(
                color: PartnerTheme.primaryBlue,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x280057FF),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: canStep ? () => _stepAnchor(-1) : null,
                    icon: Icon(
                      Icons.chevron_left_rounded,
                      color: canStep ? Colors.white : Colors.white30,
                      size: 28,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _rangeHeaderText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'মোট বিক্রি',
                          style: TextStyle(
                            color: Color(0xFFFDE68A),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          PartnerFinanceService.formatTaka(totalSales),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: canStep ? () => _stepAnchor(1) : null,
                    icon: Icon(
                      Icons.chevron_right_rounded,
                      color: canStep ? Colors.white : Colors.white30,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. 5-Tab Period Selector: দিন | মাস | বছর | সব সময় | কাস্টম
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final (key, label) in const [
                  ('day', 'দিন'),
                  ('month', 'মাস'),
                  ('year', 'বছর'),
                  ('all', 'সব সময়'),
                  ('custom', 'কাস্টম'),
                ]) ...[
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        if (key == 'custom') {
                          _pickCustomRange();
                        } else {
                          setState(() {
                            _mode = key;
                            _anchor = DateTime.now();
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                        decoration: BoxDecoration(
                          color: _mode == key ? PartnerTheme.primaryBlue : cardBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _mode == key ? PartnerTheme.primaryBlue : borderCol,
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
                                size: 13,
                                color: _mode == key ? Colors.white : PartnerTheme.dangerRose,
                              ),
                              const SizedBox(width: 2),
                            ],
                            Flexible(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _mode == key ? Colors.white : null,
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
          ),
          const SizedBox(height: 10),

          // 3. Search Bar: অনুসন্ধান করুন (নাম, মোবাইল, রিসিপ্ট)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              decoration: InputDecoration(
                hintText: 'অনুসন্ধান করুন (নাম, মোবাইল, রিসিপ্ট)',
                hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 21,
                  color: PartnerTheme.primaryBlue,
                ),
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
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: PartnerTheme.primaryBlue),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: PartnerTheme.primaryBlue.withValues(alpha: 0.55),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: PartnerTheme.primaryBlue,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 4. Receipt List Cards
          Expanded(
            child: invoices.isEmpty
                ? Center(
                    child: Text(
                      'এই সময়ে কোনো বিক্রির রিসিপ্ট পাওয়া যায়নি',
                      style: TextStyle(fontSize: 13, color: mutedCol),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
                    itemCount: invoices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final inv = invoices[i];
                      final itemCount = inv.items.length;
                      final itemNames = inv.items
                          .map((e) => (e['name'] ?? '').toString())
                          .where((e) => e.isNotEmpty)
                          .take(3)
                          .join(', ');
                      final subtitleLine = [
                        if (itemNames.isNotEmpty) itemNames,
                        if (inv.customerName.isNotEmpty) inv.customerName,
                      ].join(' • ');
                      final payLabel = inv.dueAmount > 0 && inv.paidAmount <= 0
                          ? 'বাকি'
                          : (inv.paymentMethod.isNotEmpty
                              ? inv.paymentMethod
                              : 'নগদ টাকা');

                      return InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => InvoiceVoucherScreen(invoice: inv),
                          ),
                        ),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark ? cardBg : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderCol),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'রিসিপ্ট # ${inv.invoiceNo}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: mutedCol,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${PartnerFinanceService.toBn(itemCount)} আইটেম',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: mutedCol,
                                      ),
                                    ),
                                    if (subtitleLine.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        subtitleLine,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: mutedCol,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    PartnerFinanceService.formatTaka(inv.total),
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: inv.dueAmount > 0 && inv.paidAmount <= 0
                                          ? PartnerTheme.dangerRose
                                          : PartnerTheme.primaryBlue,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      payLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _fmtCardDateTime(inv.date),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: mutedCol,
                                      fontWeight: FontWeight.w600,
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
    );
  }
}
