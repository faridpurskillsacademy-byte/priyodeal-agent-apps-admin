import 'dart:io';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';

/// Full-page Staff Report ("স্টাফ রিপোর্ট") accessible from Home Quick Actions.
/// Features:
/// - AppBar Download icon (PDF / Excel export)
/// - Single-line Search bar + Category filter icon + Date range picker icon
/// - Separate compact cards per staff for Sales, Purchase, Expense, Sale Return,
///   Purchase Return, Cash In, Cash Out, and Product Entries.
class StaffReportScreen extends StatefulWidget {
  const StaffReportScreen({super.key});

  @override
  State<StaffReportScreen> createState() => _StaffReportScreenState();
}

class _StaffReportScreenState extends State<StaffReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _searchQuery = '';
  String _categoryFilter = 'সব ক্যাটাগরি';
  String _datePeriod = 'all'; // all, today, yesterday, week, month, custom
  DateTimeRange? _dateRange;

  String get _datePeriodLabel {
    switch (_datePeriod) {
      case 'today':
        return 'আজ';
      case 'yesterday':
        return 'গতকাল';
      case 'week':
        return 'সপ্তাহ';
      case 'month':
        return 'এই মাস';
      case 'custom':
        if (_dateRange == null) return 'তারিখ';
        return '${_fmtDate(_dateRange!.start)} - ${_fmtDate(_dateRange!.end)}';
      default:
        return 'সব তারিখ';
    }
  }

  static const List<String> _categoryOptions = [
    'সব ক্যাটাগরি',
    'বিক্রয়',
    'ক্রয়',
    'খরচ',
    'বিক্রয় ফেরত',
    'ক্রয় ফেরত',
    'ক্যাশ ইন',
    'ক্যাশ আউট',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) return;
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _searchQuery = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  String _fmtDate(DateTime d) =>
      '${PartnerFinanceService.toBn(d.day).padLeft(2, '০')}/${PartnerFinanceService.toBn(d.month).padLeft(2, '০')}';

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      initialDateRange: _dateRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      confirmText: 'ফিল্টার',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() {
        _dateRange = picked;
        _datePeriod = 'custom';
      });
    }
  }

  bool _matchesDate(DateTime dt) => PartnerFinanceService.inPeriod(
        dt,
        _datePeriod,
        null,
        _dateRange?.start,
        _dateRange?.end,
      );

  bool _matchesStaffText(String text, StaffMember s) {
    final lower = text.toLowerCase();
    final name = s.name.trim().toLowerCase();
    if (name.isEmpty) return false;
    return lower.contains(name) || lower.contains(s.id.toLowerCase());
  }

  bool _isPurchaseReturnTx(LedgerTransaction t) {
    final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return (t.id.startsWith('RET-') || txt.contains('ফেরত') || txt.contains('return')) &&
        (txt.contains('ক্রয়') || txt.contains('ক্রয়') || txt.contains('সাপ্লায়ার') || txt.contains('purchase'));
  }

  bool _isSaleReturnTx(LedgerTransaction t) {
    final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return (t.id.startsWith('RET-') || txt.contains('ফেরত') || txt.contains('return')) &&
        !_isPurchaseReturnTx(t);
  }

  bool _isPurchaseTx(LedgerTransaction t) {
    if (_isPurchaseReturnTx(t)) return false;
    final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return t.id.startsWith('PO-') ||
        txt.contains('ক্রয়') ||
        txt.contains('ক্রয়') ||
        txt.contains('সাপ্লায়ার') ||
        txt.contains('purchase');
  }

  bool _matchesCategoryFilter(LedgerTransaction t) {
    switch (_categoryFilter) {
      case 'বিক্রয়':
        return PartnerFinanceService.isStrictSaleTransaction(t);
      case 'ক্রয়':
        return _isPurchaseTx(t);
      case 'খরচ':
        return PartnerFinanceService.isOperatingExpense(t);
      case 'বিক্রয় ফেরত':
        return _isSaleReturnTx(t);
      case 'ক্রয় ফেরত':
        return _isPurchaseReturnTx(t);
      case 'ক্যাশ ইন':
        return PartnerFinanceService.isStrictIncome(t);
      case 'ক্যাশ আউট':
        return PartnerFinanceService.isStrictExpense(t) || t.type == TransactionType.drawings;
      default:
        return true;
    }
  }

  _StaffMetrics _computeMetrics(StaffMember s, int staffCount) {
    final isOwner = s.role.toLowerCase() == 'owner';
    final periodInvoices = PartnerFinanceService.activeInvoices
        .where((i) => _matchesDate(i.date))
        .toList();
    final periodTxs = PartnerFinanceService.transactions
        .where((t) => _matchesDate(t.timestamp) && _matchesCategoryFilter(t))
        .toList();

    final staffInvoices = periodInvoices.where((inv) {
      final meta = '${inv.customerName} ${inv.paymentMethod} ${inv.invoiceNo}';
      if (_matchesStaffText(meta, s)) return true;
      return isOwner && staffCount == 1;
    }).toList();

    final soldProducts = <String, double>{};
    double totalSales = 0;
    for (final inv in staffInvoices) {
      totalSales += inv.total;
      for (final item in inv.items) {
        final name = (item['name'] ?? 'পণ্য').toString();
        final qty = (item['qty'] as num?)?.toDouble() ?? 1;
        soldProducts[name] = (soldProducts[name] ?? 0) + qty;
      }
    }

    final staffTxs = periodTxs.where((t) {
      final meta = '${t.customerName} ${t.note} ${t.category}';
      if (_matchesStaffText(meta, s)) return true;
      return isOwner && staffCount == 1;
    }).toList();

    double purchaseTotal = 0;
    int purchaseCount = 0;
    double expenseTotal = 0;
    int expenseCount = 0;
    double saleReturnTotal = 0;
    int saleReturnCount = 0;
    double purchaseReturnTotal = 0;
    int purchaseReturnCount = 0;
    double cashIn = 0;
    double cashOut = 0;

    for (final t in staffTxs) {
      if (_isPurchaseReturnTx(t)) {
        purchaseReturnCount++;
        purchaseReturnTotal += t.amount;
      } else if (_isSaleReturnTx(t)) {
        saleReturnCount++;
        saleReturnTotal += t.amount;
      } else if (_isPurchaseTx(t)) {
        purchaseCount++;
        purchaseTotal += t.amount;
      } else if (PartnerFinanceService.isOperatingExpense(t)) {
        expenseCount++;
        expenseTotal += t.amount;
      }

      if (PartnerFinanceService.isStrictIncome(t)) {
        cashIn += t.amount;
      } else if (PartnerFinanceService.isStrictExpense(t) ||
          t.type == TransactionType.drawings) {
        cashOut += t.amount;
      }
    }

    final productEntryCount = isOwner && staffCount == 1
        ? PartnerFinanceService.products.length
        : soldProducts.length;

    return _StaffMetrics(
      staff: s,
      totalSales: totalSales,
      invoiceCount: staffInvoices.length,
      purchaseTotal: purchaseTotal,
      purchaseCount: purchaseCount,
      expenseTotal: expenseTotal,
      expenseCount: expenseCount,
      saleReturnTotal: saleReturnTotal,
      saleReturnCount: saleReturnCount,
      purchaseReturnTotal: purchaseReturnTotal,
      purchaseReturnCount: purchaseReturnCount,
      cashIn: cashIn,
      cashOut: cashOut,
      productEntryCount: productEntryCount,
      soldProducts: soldProducts,
      transactions: staffTxs,
    );
  }

  Future<void> _exportReport(
    List<_StaffMetrics> metricsList, {
    required bool isExcel,
  }) async {
    final dateText = _datePeriodLabel;
    final allTxs = metricsList.expand((m) => m.transactions).toList();
    final totalIn = metricsList.fold(0.0, (s, m) => s + m.cashIn);
    final totalOut = metricsList.fold(0.0, (s, m) => s + m.cashOut);

    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title: 'স্টাফ রিপোর্ট (${PartnerFinanceService.activeOutletName})',
        subtitle:
            'ক্যাটাগরি: $_categoryFilter • তারিখ: $dateText • স্টাফ: ${metricsList.length} জন • এন্ট্রি: ${allTxs.length}টি',
        list: allTxs,
        totalIn: totalIn,
        totalOut: totalOut,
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

  void _openStaffDetail(_StaffMetrics m) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _StaffFullDetailPage(
          metrics: m,
          metricsGrid: _metricsGrid(m),
          onExport: (isExcel) => _exportReport([m], isExcel: isExcel),
        ),
      ),
    );
  }

  Widget _miniQuoteCard(String label, String value, String sub, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (sub.isNotEmpty)
            Text(
              sub,
              style: const TextStyle(fontSize: 9.5, color: Colors.grey, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }

  Widget _metricsGrid(_StaffMetrics m) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _miniQuoteCard(
                'বিক্রয়',
                PartnerFinanceService.formatTaka(m.totalSales),
                '${PartnerFinanceService.toBn(m.invoiceCount)}টি বিল',
                PartnerTheme.primaryBlue,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _miniQuoteCard(
                'ক্রয়',
                PartnerFinanceService.formatTaka(m.purchaseTotal),
                '${PartnerFinanceService.toBn(m.purchaseCount)}টি এন্ট্রি',
                const Color(0xFF4F46E5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _miniQuoteCard(
                'বিক্রয় ফেরত',
                PartnerFinanceService.formatTaka(m.saleReturnTotal),
                '${PartnerFinanceService.toBn(m.saleReturnCount)}টি ফেরত',
                const Color(0xFFEA580C),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _miniQuoteCard(
                'ক্রয় ফেরত',
                PartnerFinanceService.formatTaka(m.purchaseReturnTotal),
                '${PartnerFinanceService.toBn(m.purchaseReturnCount)}টি ফেরত',
                const Color(0xFFD97706),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _miniQuoteCard(
                'খরচ এন্ট্রি',
                PartnerFinanceService.formatTaka(m.expenseTotal),
                '${PartnerFinanceService.toBn(m.expenseCount)}টি এন্ট্রি',
                PartnerTheme.dangerRose,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _miniQuoteCard(
                'প্রোডাক্ট এন্ট্রি',
                '${PartnerFinanceService.toBn(m.productEntryCount)}টি',
                'মোট পণ্য রেকর্ড',
                const Color(0xFF0284C7),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _miniQuoteCard(
                'ক্যাশ ইন',
                PartnerFinanceService.formatTaka(m.cashIn),
                'মোট জমা',
                PartnerTheme.primaryEmerald,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _miniQuoteCard(
                'ক্যাশ আউট',
                PartnerFinanceService.formatTaka(m.cashOut),
                'মোট ব্যয়/আউট',
                const Color(0xFFBE123C),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final allStaff = PartnerFinanceService.staffMembers;
    final qLow = _searchQuery.toLowerCase();
    final filteredStaff = allStaff.where((s) {
      if (qLow.isEmpty) return true;
      return s.name.toLowerCase().contains(qLow) ||
          s.role.toLowerCase().contains(qLow) ||
          s.permissionsSummary.toLowerCase().contains(qLow);
    }).toList();

    final metricsList = filteredStaff
        .map((s) => _computeMetrics(s, allStaff.length))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'স্টাফ রিপোর্ট',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'লেনদেনভিত্তিক আলাদা রিপোর্ট',
            icon: const Icon(Icons.assessment_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _StaffCategoryReportsPage(
                    transactions: metricsList.expand((m) => m.transactions).toList(),
                    dateLabel: _datePeriodLabel,
                  ),
                ),
              );
            },
          ),
          PopupMenuButton<bool>(
            tooltip: 'রিপোর্ট ডাউনলোড',
            icon: const Icon(Icons.download_rounded),
            onSelected: (isExcel) =>
                _exportReport(metricsList, isExcel: isExcel),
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
          // Single-Line Search Bar + Category Filter Icon + Date Picker Icon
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
                        onChanged: (v) => setState(() => _searchQuery = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'স্টাফের নাম বা রোল খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 19,
                            color: PartnerTheme.primaryBlue,
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_searchQuery.isNotEmpty)
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 17),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                              IconButton(
                                tooltip: 'ভয়েস সার্চ',
                                icon: Icon(
                                  _isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 19,
                                  color: _isListening
                                      ? PartnerTheme.dangerRose
                                      : PartnerTheme.primaryBlue,
                                ),
                                onPressed: _toggleVoiceSearch,
                              ),
                            ],
                          ),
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
                    // Category Filter Icon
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
                    // Date Filter Icon (আজ, গতকাল, সপ্তাহ, এই মাস, সব + ইচ্ছামতো তারিখ)
                    PopupMenuButton<String>(
                      tooltip: 'তারিখ ফিল্টার',
                      initialValue: _datePeriod,
                      onSelected: (v) {
                        if (v == 'custom') {
                          _pickDateRange();
                        } else {
                          setState(() {
                            _datePeriod = v;
                            _dateRange = null;
                          });
                        }
                      },
                      itemBuilder: (_) => [
                        for (final (key, label) in const [
                          ('today', 'আজ'),
                          ('yesterday', 'গতকাল'),
                          ('week', 'সপ্তাহ (৭ দিন)'),
                          ('month', 'এই মাস'),
                          ('all', 'সব তারিখ'),
                          ('custom', 'ইচ্ছামতো তারিখ বাছুন'),
                        ])
                          PopupMenuItem<String>(
                            value: key,
                            child: Row(
                              children: [
                                Icon(
                                  key == 'custom'
                                      ? Icons.calendar_today_rounded
                                      : (_datePeriod == key
                                          ? Icons.check_circle_rounded
                                          : Icons.circle_outlined),
                                  size: 16,
                                  color: (_datePeriod == key || key == 'custom')
                                      ? PartnerTheme.primaryBlue
                                      : mutedCol,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: _datePeriod == key
                                        ? FontWeight.w600
                                        : FontWeight.w600,
                                    color: _datePeriod == key
                                        ? PartnerTheme.primaryBlue
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _datePeriod != 'all'
                              ? PartnerTheme.primaryBlue.withValues(alpha: 0.12)
                              : cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _datePeriod != 'all'
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Icon(
                          Icons.date_range_rounded,
                          size: 20,
                          color: _datePeriod != 'all'
                              ? PartnerTheme.primaryBlue
                              : mutedCol,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_categoryFilter != 'সব ক্যাটাগরি' || _datePeriod != 'all') ...[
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
                      if (_datePeriod != 'all')
                        InputChip(
                          label: Text(
                            _datePeriodLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () => setState(() {
                            _datePeriod = 'all';
                            _dateRange = null;
                          }),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Per-Staff Report Cards
          Expanded(
            child: metricsList.isEmpty
                ? Center(
                    child: Text(
                      'কোনো স্টাফ পাওয়া যায়নি',
                      style: TextStyle(color: mutedCol, fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                    itemCount: metricsList.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final m = metricsList[i];
                      final s = m.staff;
                      final hasPhoto = s.avatarPath != null &&
                          s.avatarPath!.isNotEmpty &&
                          File(s.avatarPath!).existsSync();

                      return InkWell(
                        onTap: () => _openStaffDetail(m),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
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
                                  CircleAvatar(
                                    radius: 21,
                                    backgroundColor: PartnerTheme.primaryBlue
                                        .withValues(alpha: 0.12),
                                    backgroundImage: hasPhoto
                                        ? FileImage(File(s.avatarPath!))
                                        : null,
                                    child: hasPhoto
                                        ? null
                                        : Text(
                                            s.name.isNotEmpty ? s.name[0] : 'স',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: PartnerTheme.primaryBlue,
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 10),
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
                                          '${s.role}${s.phone.trim().isNotEmpty ? ' • ${s.phone}' : ''} • বিস্তারিত দেখতে ট্যাপ করুন',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: mutedCol,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: mutedCol,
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

class _StaffMetrics {
  final StaffMember staff;
  final double totalSales;
  final int invoiceCount;
  final double purchaseTotal;
  final int purchaseCount;
  final double expenseTotal;
  final int expenseCount;
  final double saleReturnTotal;
  final int saleReturnCount;
  final double purchaseReturnTotal;
  final int purchaseReturnCount;
  final double cashIn;
  final double cashOut;
  final int productEntryCount;
  final Map<String, double> soldProducts;
  final List<LedgerTransaction> transactions;

  const _StaffMetrics({
    required this.staff,
    required this.totalSales,
    required this.invoiceCount,
    required this.purchaseTotal,
    required this.purchaseCount,
    required this.expenseTotal,
    required this.expenseCount,
    required this.saleReturnTotal,
    required this.saleReturnCount,
    required this.purchaseReturnTotal,
    required this.purchaseReturnCount,
    required this.cashIn,
    required this.cashOut,
    required this.productEntryCount,
    required this.soldProducts,
    required this.transactions,
  });
}

/// Dedicated tabbed report page opened from the AppBar Report icon in
/// [StaffReportScreen], letting the user view and download separate reports
/// for Sales, Purchase, Expense, Sale Return, Purchase Return, Cash In, and Cash Out.
class _StaffCategoryReportsPage extends StatefulWidget {
  final List<LedgerTransaction> transactions;
  final String dateLabel;

  const _StaffCategoryReportsPage({
    required this.transactions,
    required this.dateLabel,
  });

  @override
  State<_StaffCategoryReportsPage> createState() =>
      _StaffCategoryReportsPageState();
}

class _StaffCategoryReportsPageState extends State<_StaffCategoryReportsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  static const List<({String key, String label, Color color})> _tabs = [
    (key: 'all', label: 'সব লেনদেন', color: PartnerTheme.primaryBlue),
    (key: 'sale', label: 'বিক্রয়', color: PartnerTheme.primaryBlue),
    (key: 'purchase', label: 'ক্রয়', color: Color(0xFF4F46E5)),
    (key: 'expense', label: 'খরচ', color: PartnerTheme.dangerRose),
    (key: 'sale_return', label: 'বিক্রয় ফেরত', color: Color(0xFFEA580C)),
    (key: 'purchase_return', label: 'ক্রয় ফেরত', color: Color(0xFFD97706)),
    (key: 'cash_in', label: 'ক্যাশ ইন', color: PartnerTheme.primaryEmerald),
    (key: 'cash_out', label: 'ক্যাশ আউট', color: Color(0xFFBE123C)),
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: _tabs.length, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  bool _isPurchaseReturn(LedgerTransaction t) {
    final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return (t.id.startsWith('RET-') || txt.contains('ফেরত') || txt.contains('return')) &&
        (txt.contains('ক্রয়') || txt.contains('ক্রয়') || txt.contains('সাপ্লায়ার') || txt.contains('purchase'));
  }

  bool _isSaleReturn(LedgerTransaction t) {
    final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return (t.id.startsWith('RET-') || txt.contains('ফেরত') || txt.contains('return')) &&
        !_isPurchaseReturn(t);
  }

  bool _isPurchase(LedgerTransaction t) {
    if (_isPurchaseReturn(t)) return false;
    final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    return t.id.startsWith('PO-') ||
        txt.contains('ক্রয়') ||
        txt.contains('ক্রয়') ||
        txt.contains('সাপ্লায়ার') ||
        txt.contains('purchase');
  }

  List<LedgerTransaction> _listForKey(String key) {
    return widget.transactions.where((t) {
      switch (key) {
        case 'sale':
          return PartnerFinanceService.isStrictSaleTransaction(t);
        case 'purchase':
          return _isPurchase(t);
        case 'expense':
          return PartnerFinanceService.isOperatingExpense(t);
        case 'sale_return':
          return _isSaleReturn(t);
        case 'purchase_return':
          return _isPurchaseReturn(t);
        case 'cash_in':
          return PartnerFinanceService.isStrictIncome(t);
        case 'cash_out':
          return PartnerFinanceService.isStrictExpense(t) ||
              t.type == TransactionType.drawings;
        default:
          return true;
      }
    }).toList();
  }

  Future<void> _exportActive({required bool isExcel}) async {
    final tab = _tabs[_tabCtrl.index];
    final list = _listForKey(tab.key);
    final totalIn = list
        .where(PartnerFinanceService.isStrictIncome)
        .fold(0.0, (s, t) => s + t.amount);
    final totalOut = list
        .where((t) => !PartnerFinanceService.isStrictIncome(t))
        .fold(0.0, (s, t) => s + t.amount);
    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title: 'স্টাফ ${tab.label} রিপোর্ট (${PartnerFinanceService.activeOutletName})',
        subtitle: 'তারিখ: ${widget.dateLabel} • মোট এন্ট্রি: ${list.length}টি',
        list: list,
        totalIn: totalIn,
        totalOut: totalOut,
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

  String _fmtDateTime(DateTime d) =>
      '${PartnerFinanceService.toBn(d.day).padLeft(2, '০')}/${PartnerFinanceService.toBn(d.month).padLeft(2, '০')} • ${PartnerFinanceService.toBn(d.hour).padLeft(2, '০')}:${PartnerFinanceService.toBn(d.minute).padLeft(2, '০')}';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'লেনদেনভিত্তিক আলাদা রিপোর্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          PopupMenuButton<bool>(
            tooltip: 'ডাউনলোড',
            icon: const Icon(Icons.download_rounded),
            onSelected: (isExcel) => _exportActive(isExcel: isExcel),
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
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          tabs: _tabs.map((t) => Tab(text: t.label)).toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: _tabs.map((tab) {
          final list = _listForKey(tab.key);
          final totalAmt = list.fold(0.0, (s, t) => s + t.amount);
          return Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tab.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tab.color.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${tab.label} (${widget.dateLabel})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: tab.color,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'মোট ${PartnerFinanceService.toBn(list.length)}টি লেনদেন',
                          style: TextStyle(fontSize: 11, color: mutedCol),
                        ),
                      ],
                    ),
                    Text(
                      PartnerFinanceService.formatTaka(totalAmt),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: tab.color,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Text(
                          'এই খাতে কোনো লেনদেন পাওয়া যায়নি',
                          style: TextStyle(fontSize: 13, color: mutedCol),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final t = list[i];
                          final isIn = PartnerFinanceService.isStrictIncome(t);
                          final col = isIn
                              ? PartnerTheme.primaryEmerald
                              : PartnerTheme.dangerRose;
                          return Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderCol),
                            ),
                            child: ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                radius: 17,
                                backgroundColor: col.withValues(alpha: 0.12),
                                child: Icon(
                                  isIn
                                      ? Icons.arrow_downward_rounded
                                      : Icons.arrow_upward_rounded,
                                  size: 16,
                                  color: col,
                                ),
                              ),
                              title: Text(
                                t.customerName.isNotEmpty
                                    ? t.customerName
                                    : (t.category.isNotEmpty
                                        ? t.category
                                        : tab.label),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${PartnerFinanceService.accountTypeLabel(t.accountType)} • ${_fmtDateTime(t.timestamp)}${t.note.isNotEmpty ? '\n${t.note}' : ''}',
                                style: TextStyle(fontSize: 11, color: mutedCol),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Text(
                                '${isIn ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: col,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

// Full-Page Individual Staff Detail Report (Search + Voice + Category + Clock/Date Filter)
class _StaffFullDetailPage extends StatefulWidget {
  final _StaffMetrics metrics;
  final Widget metricsGrid;
  final void Function(bool isExcel) onExport;

  const _StaffFullDetailPage({
    required this.metrics,
    required this.metricsGrid,
    required this.onExport,
  });

  @override
  State<_StaffFullDetailPage> createState() => _StaffFullDetailPageState();
}

class _StaffFullDetailPageState extends State<_StaffFullDetailPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _query = '';
  String _category = 'সব';
  String _datePreset = 'all'; // all, today, month, year, custom
  DateTimeRange? _customRange;

  static const List<String> _cats = [
    'সব',
    'বিক্রয়',
    'ক্রয়',
    'খরচ',
    'ফেরত',
    'ক্যাশ ইন',
    'ক্যাশ আউট',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) return;
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _query = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  void _openDateSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'তারিখ ও সময় ফিল্টার',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (final opt in const [
              ('today', 'আজ'),
              ('month', 'এই মাস'),
              ('year', 'এই বছর'),
              ('all', 'সব সময়'),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  opt.$2,
                  style: TextStyle(
                    fontWeight: _datePreset == opt.$1
                        ? FontWeight.w600
                        : FontWeight.w600,
                    color: _datePreset == opt.$1
                        ? PartnerTheme.primaryBlue
                        : null,
                  ),
                ),
                trailing: _datePreset == opt.$1
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: PartnerTheme.primaryBlue,
                      )
                    : null,
                onTap: () {
                  setState(() {
                    _datePreset = opt.$1;
                    _customRange = null;
                  });
                  Navigator.pop(ctx);
                },
              ),
            const Divider(),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                final now = DateTime.now();
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(now.year - 2),
                  lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
                  initialDateRange: _customRange ??
                      DateTimeRange(
                        start: DateTime(now.year, now.month, 1),
                        end: now,
                      ),
                );
                if (picked != null && mounted) {
                  setState(() {
                    _customRange = picked;
                    _datePreset = 'custom';
                  });
                }
              },
              icon: const Icon(Icons.date_range_rounded, size: 18),
              label: const Text('কাস্টম তারিখ নির্বাচন করুন'),
            ),
          ],
        ),
      ),
    );
  }

  bool _matchesDate(DateTime d) {
    final now = DateTime.now();
    switch (_datePreset) {
      case 'today':
        return d.year == now.year && d.month == now.month && d.day == now.day;
      case 'month':
        return d.year == now.year && d.month == now.month;
      case 'year':
        return d.year == now.year;
      case 'custom':
        if (_customRange == null) return true;
        final s = DateTime(
          _customRange!.start.year,
          _customRange!.start.month,
          _customRange!.start.day,
        );
        final e = DateTime(
          _customRange!.end.year,
          _customRange!.end.month,
          _customRange!.end.day,
          23,
          59,
          59,
        );
        return !d.isBefore(s) && !d.isAfter(e);
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final m = widget.metrics;

    final qLow = _query.trim().toLowerCase();
    final txs = m.transactions.where((t) {
      if (!_matchesDate(t.timestamp)) return false;
      if (_category == 'ক্যাশ ইন' && !PartnerFinanceService.isStrictIncome(t)) {
        return false;
      }
      if (_category == 'ক্যাশ আউট' && PartnerFinanceService.isStrictIncome(t)) {
        return false;
      }
      if (_category != 'সব' &&
          _category != 'ক্যাশ ইন' &&
          _category != 'ক্যাশ আউট') {
        final hay = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
        if (!hay.contains(_category.toLowerCase())) return false;
      }
      if (qLow.isNotEmpty) {
        final hay = '${t.customerName} ${t.category} ${t.note}'.toLowerCase();
        if (!hay.contains(qLow)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.staff.name,
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            Text(
              m.staff.role,
              style: TextStyle(fontSize: 11, color: mutedCol),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(
              Icons.picture_as_pdf_outlined,
              color: PartnerTheme.dangerRose,
              size: 20,
            ),
            onPressed: () => widget.onExport(false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(
              Icons.table_chart_outlined,
              color: PartnerTheme.primaryEmerald,
              size: 20,
            ),
            onPressed: () => widget.onExport(true),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          // Search Bar + Voice Search + Category Filter + Clock/Date Filter Icon
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'লেনদেন বা পণ্য খুঁজুন...',
                    hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_query.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          ),
                        IconButton(
                          tooltip: 'ভয়েস সার্চ',
                          icon: Icon(
                            _isListening
                                ? Icons.mic_rounded
                                : Icons.mic_none_rounded,
                            size: 19,
                            color: _isListening
                                ? PartnerTheme.dangerRose
                                : PartnerTheme.primaryBlue,
                          ),
                          onPressed: _toggleVoice,
                        ),
                      ],
                    ),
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
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: 'ক্যাটাগরি',
                onSelected: (v) => setState(() => _category = v),
                itemBuilder: (_) => _cats
                    .map(
                      (c) => PopupMenuItem(
                        value: c,
                        child: Text(
                          c,
                          style: TextStyle(
                            fontWeight: _category == c
                                ? FontWeight.w600
                                : FontWeight.w600,
                            color: _category == c
                                ? PartnerTheme.primaryBlue
                                : null,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _category != 'সব'
                        ? PartnerTheme.primaryBlue
                        : cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _category != 'সব'
                          ? PartnerTheme.primaryBlue
                          : borderCol,
                    ),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 20,
                    color: _category != 'সব'
                        ? Colors.white
                        : PartnerTheme.primaryBlue,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _openDateSheet,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _datePreset != 'all'
                        ? PartnerTheme.primaryBlue
                        : cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _datePreset != 'all'
                          ? PartnerTheme.primaryBlue
                          : borderCol,
                    ),
                  ),
                  child: Icon(
                    Icons.access_time_rounded,
                    size: 20,
                    color: _datePreset != 'all'
                        ? Colors.white
                        : PartnerTheme.primaryBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          widget.metricsGrid,
          const SizedBox(height: 16),
          Text(
            'সকল লেনদেনের রিপোর্ট (${PartnerFinanceService.toBn(txs.length)}টি)',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (txs.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Center(
                child: Text(
                  'এই ফিল্টারে কোনো লেনদেনের রেকর্ড নেই',
                  style: TextStyle(fontSize: 12.5, color: mutedCol),
                ),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: txs.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final t = entry.value;
                  final isIn = PartnerFinanceService.isStrictIncome(t);
                  final amtColor = isIn
                      ? PartnerTheme.primaryEmerald
                      : PartnerTheme.dangerRose;
                  final dt =
                      '${PartnerFinanceService.toBn(t.timestamp.day)}/${PartnerFinanceService.toBn(t.timestamp.month)} • ${PartnerFinanceService.toBn(t.timestamp.hour).padLeft(2, '০')}:${PartnerFinanceService.toBn(t.timestamp.minute).padLeft(2, '০')}';
                  return Column(
                    children: [
                      if (idx > 0) Divider(height: 1, color: borderCol),
                      ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: amtColor.withValues(alpha: 0.12),
                          child: Icon(
                            isIn
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            size: 16,
                            color: amtColor,
                          ),
                        ),
                        title: Text(
                          t.customerName.isNotEmpty
                              ? t.customerName
                              : (t.category.isNotEmpty ? t.category : 'লেনদেন'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${PartnerFinanceService.accountTypeLabel(t.accountType)} • $dt${t.note.isNotEmpty ? '\n${t.note}' : ''}',
                          style: TextStyle(fontSize: 10.5, color: mutedCol),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          '${isIn ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: amtColor,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          if (m.soldProducts.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'বিক্রিত পণ্যের তালিকা',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: m.soldProducts.entries
                    .map(
                      (e) => ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.shopping_bag_outlined,
                          size: 18,
                          color: PartnerTheme.primaryBlue,
                        ),
                        title: Text(
                          e.key,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: Text(
                          '${PartnerFinanceService.toBn(e.value.round())}টি',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
