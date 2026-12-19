import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';

class FinancialStatementScreen extends StatefulWidget {
  final String initialView; // 'all' | 'income' | 'sales' | 'expense'

  const FinancialStatementScreen({super.key, this.initialView = 'all'});

  @override
  State<FinancialStatementScreen> createState() =>
      _FinancialStatementScreenState();
}

class _FinancialStatementScreenState extends State<FinancialStatementScreen> {
  // 'today' | 'month' | 'custom'
  String _periodMode = 'month';
  DateTimeRange? _customRange;
  late String _activeView;

  @override
  void initState() {
    super.initState();
    _activeView = widget.initialView;
  }

  String _formatDateBn(DateTime d) =>
      '${PartnerFinanceService.toBn(d.day).padLeft(2, '০')}/${PartnerFinanceService.toBn(d.month).padLeft(2, '০')}';

  String get _customRangeLabel {
    if (_customRange == null) return 'তারিখ ফিল্টার';
    return '${_formatDateBn(_customRange!.start)} - ${_formatDateBn(_customRange!.end)}';
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      initialDateRange:
          _customRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      saveText: 'প্রয়োগ করুন',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _periodMode = 'custom';
      });
    }
  }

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

  String _monthTitle(int monthsBack) {
    if (monthsBack < 0) return 'সব সময় (৩ মাস)';
    final now = DateTime.now();
    final target = DateTime(now.year, now.month - monthsBack, 1);
    final label =
        '${_bnMonths[target.month - 1]} ${PartnerFinanceService.toBn(target.year)}';
    if (monthsBack == 0) return 'এই মাস ($label)';
    if (monthsBack == 1) return 'পূর্বের মাস ($label)';
    return label;
  }

  _MonthlySnapshot _snapshotFor(
    String label,
    List<LedgerTransaction> txs,
    List<BusinessSaleInvoice> invs,
  ) {
    final activeInvs = invs.where((i) => !i.isCancelled).toList();
    final flowTxs = txs.where(PartnerFinanceService.countsAsFlow).toList();
    final incomeTxs = flowTxs
        .where((t) => t.type == TransactionType.cashIn)
        .toList();
    final expenseTxs = flowTxs
        .where((t) => t.type == TransactionType.dueOut)
        .toList();
    final currentAccounts = PartnerFinanceService.accounts
        .map((a) => _AccountRow(name: a.name, balance: a.balance))
        .toList();
    return _MonthlySnapshot(
      periodLabel: label,
      income: incomeTxs.fold(0.0, (s, t) => s + t.amount),
      sales: activeInvs.fold(0.0, (s, i) => s + i.total),
      expenses: expenseTxs.fold(0.0, (s, t) => s + t.amount),
      invoiceCount: activeInvs.length,
      accounts: currentAccounts,
      accountTotal: currentAccounts.fold(0.0, (s, a) => s + a.balance),
      receivables: PartnerFinanceService.totalCustomerDues,
      payables: PartnerFinanceService.totalSupplierPayables,
      stockValue: PartnerFinanceService.totalStockValue,
      drawings: flowTxs
          .where((t) => t.type == TransactionType.drawings)
          .fold(0.0, (s, t) => s + t.amount),
      vat: activeInvs.fold(0.0, (s, i) => s + i.vatAmount),
      // Real P&L: revenue - COGS (order item costs) - operating exp.
      revenue: PartnerFinanceService.revenueFor(activeInvs),
      cogs: PartnerFinanceService.cogsFor(activeInvs),
      operatingExpenses: expenseTxs
          .where(PartnerFinanceService.isOperatingExpense)
          .fold(0.0, (s, t) => s + t.amount),
      incomeByCategory: PartnerFinanceService.categoryTotals(incomeTxs),
      expenseByCategory: PartnerFinanceService.categoryTotals(expenseTxs),
      paidSales: activeInvs.fold(0.0, (s, i) => s + i.paidAmount),
      dueSales: activeInvs.fold(0.0, (s, i) => s + i.dueAmount),
    );
  }

  _MonthlySnapshot _buildSnapshot(int offset) {
    final now = DateTime.now();
    final target = DateTime(now.year, now.month - offset, 1);
    bool inMonth(DateTime d) =>
        d.year == target.year && d.month == target.month;
    return _snapshotFor(
      _monthTitle(offset),
      PartnerFinanceService.transactions
          .where((t) => inMonth(t.timestamp))
          .toList(),
      PartnerFinanceService.invoices.where((i) => inMonth(i.date)).toList(),
    );
  }

  _MonthlySnapshot _buildCustomRangeSnapshot(DateTimeRange range) {
    final start = DateTime(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    final end = DateTime(
      range.end.year,
      range.end.month,
      range.end.day,
      23,
      59,
      59,
    );
    bool inRange(DateTime d) => !d.isBefore(start) && !d.isAfter(end);
    return _snapshotFor(
      _customRangeLabel,
      PartnerFinanceService.transactions
          .where((t) => inRange(t.timestamp))
          .toList(),
      PartnerFinanceService.invoices.where((i) => inRange(i.date)).toList(),
    );
  }

  String _appBarTitle() {
    switch (_activeView) {
      case 'income':
        return 'মাসিক আয় বিবরণী';
      case 'sales':
        return 'মোট বিক্রি ও বিল';
      case 'expense':
        return 'মাসিক ব্যয় ও ক্রয়';
      default:
        return 'লাভ-লোকসান ও ভ্যাট';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final now = DateTime.now();
    final todayRange = DateTimeRange(
      start: DateTime(now.year, now.month, now.day),
      end: now,
    );
    final snap = _periodMode == 'today'
        ? _buildCustomRangeSnapshot(todayRange)
        : (_periodMode == 'custom' && _customRange != null
              ? _buildCustomRangeSnapshot(_customRange!)
              : _buildSnapshot(0));
    final prevSnap = _buildSnapshot(1);
    final erpAssetsTotal = snap.receivables + snap.stockValue;
    final erpLiabilitiesAndTaxTotal = snap.payables + snap.drawings + snap.vat;
    final netErpBalance = erpAssetsTotal - erpLiabilitiesAndTaxTotal;
    final grandBusinessWorth = snap.accountTotal + netErpBalance;

    final filteredTxs = PartnerFinanceService.transactions.where((t) {
      if (!PartnerFinanceService.countsAsFlow(t)) return false;
      if (_periodMode == 'month') {
        if (t.timestamp.year != now.year || t.timestamp.month != now.month) {
          return false;
        }
      } else if (_periodMode == 'today') {
        final start = DateTime(now.year, now.month, now.day);
        if (t.timestamp.isBefore(start)) return false;
      } else if (_periodMode == 'custom' && _customRange != null) {
        final start = DateTime(
          _customRange!.start.year,
          _customRange!.start.month,
          _customRange!.start.day,
        );
        final end = DateTime(
          _customRange!.end.year,
          _customRange!.end.month,
          _customRange!.end.day,
          23,
          59,
          59,
        );
        if (t.timestamp.isBefore(start) || t.timestamp.isAfter(end))
          return false;
      }
      if (_activeView == 'income') return t.type == TransactionType.cashIn;
      if (_activeView == 'expense') return t.type != TransactionType.cashIn;
      if (_activeView == 'sales') {
        return (t.type == TransactionType.cashIn &&
                !t.customerName.contains('আদায়')) ||
            (t.id.startsWith('CRD-') && !t.note.contains('সাপ্লায়ার'));
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _appBarTitle(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _ProfitLossChartReportPage(
                    snap: snap,
                    transactions: filteredTxs,
                    periodLabel: _periodMode == 'today'
                        ? 'আজ'
                        : (_periodMode == 'custom'
                              ? _customRangeLabel
                              : 'এই মাস'),
                  ),
                ),
              ),
              icon: const Icon(
                Icons.bar_chart_rounded,
                size: 17,
                color: PartnerTheme.primaryIndigo,
              ),
              label: const Text(
                'রিপোর্ট',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: PartnerTheme.primaryIndigo,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: PartnerTheme.primaryIndigo.withValues(
                  alpha: 0.1,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Clean Full-Width Segmented View Bar (সব বিবরণী | আয় | মোট বিক্রি | ব্যয়)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  for (final item in const [
                    ('all', 'সব বিবরণী'),
                    ('income', 'আয়'),
                    ('sales', 'মোট বিক্রি'),
                    ('expense', 'ব্যয়'),
                  ])
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _activeView = item.$1),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: _activeView == item.$1
                                ? PartnerTheme.primaryBlue
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            item.$2,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _activeView == item.$1
                                  ? Colors.white
                                  : (isDark
                                        ? Colors.white70
                                        : const Color(0xFF334155)),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 2. Clean 3-Option Period Bar: আজ | এই মাস | তারিখ ফিল্টার
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _periodMode = 'today'),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _periodMode == 'today'
                            ? PartnerTheme.primaryIndigo
                            : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _periodMode == 'today'
                              ? PartnerTheme.primaryIndigo
                              : borderCol,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'আজ',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _periodMode == 'today' ? Colors.white : null,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      _periodMode = 'month';
                      _customRange = null;
                    }),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _periodMode == 'month'
                            ? PartnerTheme.primaryIndigo
                            : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _periodMode == 'month'
                              ? PartnerTheme.primaryIndigo
                              : borderCol,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'এই মাস',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _periodMode == 'month' ? Colors.white : null,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: InkWell(
                    onTap: _pickCustomDateRange,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _periodMode == 'custom'
                            ? PartnerTheme.primaryIndigo
                            : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _periodMode == 'custom'
                              ? PartnerTheme.primaryIndigo
                              : borderCol,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.date_range_rounded,
                            size: 16,
                            color: _periodMode == 'custom'
                                ? Colors.white
                                : PartnerTheme.primaryBlue,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _periodMode == 'custom'
                                  ? _customRangeLabel
                                  : 'তারিখ ফিল্টার',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _periodMode == 'custom'
                                    ? Colors.white
                                    : null,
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
            const SizedBox(height: 12),

            if (_activeView == 'income') ...[
              _heroBanner(
                gradient: const [Color(0xFF059669), Color(0xFF047857)],
                title: '${snap.periodLabel}-এর মোট আয় (নগদ/ব্যাংক প্রাপ্তি)',
                amount: snap.income,
                sub1: 'নগদ বিক্রি + বাকি আদায় + অনলাইন সেটেলমেন্ট',
                sub2:
                    'পূর্বের মাস: ${PartnerFinanceService.formatTaka(prevSnap.income)}',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'আয়ের খাতভিত্তিক হিসাব (বিক্রি ও বাকি ভিন্ন)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const Divider(height: 16),
                      if (snap.incomeByCategory.isEmpty)
                        _rowItem(
                          'এই সময়ে কোনো আয় নেই',
                          PartnerFinanceService.formatTaka(0),
                          PartnerTheme.primaryEmerald,
                        ),
                      ...snap.incomeByCategory.entries.map(
                        (e) => _rowItem(
                          e.key,
                          PartnerFinanceService.formatTaka(e.value),
                          PartnerTheme.primaryEmerald,
                        ),
                      ),
                      const Divider(height: 16),
                      _rowItem(
                        'সর্বমোট আয় (+)',
                        PartnerFinanceService.formatTaka(snap.income),
                        PartnerTheme.primaryEmerald,
                        boldLabel: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ..._buildTxPreviewList(filteredTxs, true),
            ] else if (_activeView == 'sales') ...[
              _heroBanner(
                gradient: const [Color(0xFF1D4ED8), Color(0xFF0C2340)],
                title: '${snap.periodLabel}-এর সর্বমোট বিক্রি (Sales)',
                amount: snap.sales,
                sub1: 'নগদ বিক্রি + বাকি বিক্রি + অনলাইন ইনভয়েস',
                sub2:
                    'পূর্বের মাস: ${PartnerFinanceService.formatTaka(prevSnap.sales)}',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'মোট বিক্রি বিভাজন',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const Divider(height: 16),
                      _rowItem(
                        'পরিশোধিত বিক্রি (নগদ/ব্যাংক/MFS)',
                        PartnerFinanceService.formatTaka(snap.paidSales),
                        PartnerTheme.primaryBlue,
                      ),
                      _rowItem(
                        'বাকি বিক্রি (এই সময়ের বিলে)',
                        PartnerFinanceService.formatTaka(snap.dueSales),
                        PartnerTheme.dangerRose,
                      ),
                      _rowItem(
                        'মোট বিল সংখ্যা',
                        '${PartnerFinanceService.toBn(snap.invoiceCount)}টি ইনভয়েস',
                        PartnerTheme.primaryIndigo,
                      ),
                      const Divider(height: 16),
                      _rowItem(
                        'সর্বমোট বিক্রি',
                        PartnerFinanceService.formatTaka(snap.sales),
                        PartnerTheme.primaryBlue,
                        boldLabel: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ..._buildTxPreviewList(filteredTxs, true),
            ] else if (_activeView == 'expense') ...[
              _heroBanner(
                gradient: const [Color(0xFFE11D48), Color(0xFF9F1239)],
                title: '${snap.periodLabel}-এর মোট ব্যয় ও ক্রয়',
                amount: snap.expenses,
                sub1: 'মালামাল ক্রয় + দোকান খরচ + সাপ্লায়ার পরিশোধ',
                sub2:
                    'পূর্বের মাস: ${PartnerFinanceService.formatTaka(prevSnap.expenses)}',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ব্যয় ও ক্রয় বিবরণী',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const Divider(height: 16),
                      if (snap.expenseByCategory.isEmpty)
                        _rowItem(
                          'এই সময়ে কোনো ব্যয় নেই',
                          PartnerFinanceService.formatTaka(0),
                          PartnerTheme.dangerRose,
                        ),
                      ...snap.expenseByCategory.entries.map(
                        (e) => _rowItem(
                          e.key,
                          PartnerFinanceService.formatTaka(e.value),
                          PartnerTheme.dangerRose,
                        ),
                      ),
                      const Divider(height: 16),
                      _rowItem(
                        'সর্বমোট ব্যয় (-)',
                        PartnerFinanceService.formatTaka(snap.expenses),
                        PartnerTheme.dangerRose,
                        boldLabel: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ..._buildTxPreviewList(filteredTxs, false),
            ] else ...[
              // Net Profit Card (All View)
              _heroBanner(
                gradient: const [Color(0xFF5F55EC), Color(0xFF4338CA)],
                title: '${snap.periodLabel}-এর নিট লাভ (Net Profit)',
                amount: snap.netProfit,
                sub1: 'অনলাইন + অফলাইন সমন্বিত হিসাব',
                sub2: _customRange == null
                    ? 'পূর্বের মাস: ${PartnerFinanceService.formatTaka(prevSnap.netProfit)}'
                    : '৩ মাসের সমন্বিত লাভ',
              ),
              const SizedBox(height: 12),

              // 3 Separate Distinct Metrics (আয় vs মোট বিক্রি vs ব্যয়)
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeView = 'income'),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'মোট আয় (+)',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: PartnerTheme.primaryEmerald,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                PartnerFinanceService.formatTaka(snap.income),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'নগদ/ব্যাংক প্রাপ্তি',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeView = 'sales'),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'মোট বিক্রি',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: PartnerTheme.primaryBlue,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                PartnerFinanceService.formatTaka(snap.sales),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                '${PartnerFinanceService.toBn(snap.invoiceCount)}টি বিল',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeView = 'expense'),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'মোট ব্যয় (-)',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: PartnerTheme.dangerRose,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                PartnerFinanceService.formatTaka(snap.expenses),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'ক্রয় ও খরচ',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Accounts Summary + Separate Total
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'অ্যাকাউন্ট ব্যালেন্স বিবরণী',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            _customRange == null
                                ? 'বর্তমান স্থিতি'
                                : 'নির্বাচিত সময়ের স্থিতি',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Colors.grey,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      ...snap.accounts.map(
                        (acc) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                acc.name,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                PartnerFinanceService.formatTaka(acc.balance),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E3A8A).withValues(alpha: 0.25)
                              : const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'সর্বমোট অ্যাকাউন্ট ব্যালেন্স',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: PartnerTheme.primaryBlue,
                              ),
                            ),
                            Text(
                              PartnerFinanceService.formatTaka(
                                snap.accountTotal,
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: PartnerTheme.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // VAT, Tax & Owner's Drawings (ERP) + Separate Totals
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ভ্যাট, ট্যাক্স ও মালিকের উত্তোলন (ERP)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const Divider(height: 18),
                      _rowItem(
                        'বিক্রয় আয় (ছাড় বাদে)',
                        PartnerFinanceService.formatTaka(snap.revenue),
                        PartnerTheme.primaryEmerald,
                      ),
                      _rowItem(
                        'পণ্যের ক্রয়মূল্য (COGS) (-)',
                        PartnerFinanceService.formatTaka(snap.cogs),
                        PartnerTheme.dangerRose,
                      ),
                      _rowItem(
                        'পরিচালন খরচ (-)',
                        PartnerFinanceService.formatTaka(
                          snap.operatingExpenses,
                        ),
                        PartnerTheme.dangerRose,
                      ),
                      _rowItem(
                        'কাস্টমারের কাছে পাওনা (+)',
                        PartnerFinanceService.formatTaka(snap.receivables),
                        PartnerTheme.primaryEmerald,
                      ),
                      _rowItem(
                        'স্টক ভ্যালুয়েশন (+)',
                        PartnerFinanceService.formatTaka(snap.stockValue),
                        PartnerTheme.primaryEmerald,
                      ),
                      _rowItem(
                        'সাপ্লায়ার দেনা (-)',
                        PartnerFinanceService.formatTaka(snap.payables),
                        const Color(0xFF0284C7),
                      ),
                      _rowItem(
                        "মালিকের উত্তোলন (Owner Drawings)",
                        PartnerFinanceService.formatTaka(snap.drawings),
                        PartnerTheme.warningAmber,
                      ),
                      _rowItem(
                        'বিলে ধার্য VAT (আসল)',
                        PartnerFinanceService.formatTaka(snap.vat),
                        PartnerTheme.primaryIndigo,
                      ),
                      const Divider(height: 18),
                      _rowItem(
                        'মোট পাওনা ও স্টক সম্পদ',
                        PartnerFinanceService.formatTaka(erpAssetsTotal),
                        PartnerTheme.primaryEmerald,
                        boldLabel: true,
                      ),
                      _rowItem(
                        'মোট দেনা, উত্তোলন ও ভ্যাট',
                        PartnerFinanceService.formatTaka(
                          erpLiabilitiesAndTaxTotal,
                        ),
                        PartnerTheme.dangerRose,
                        boldLabel: true,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF312E81).withValues(alpha: 0.35)
                              : const Color(0xFFF5F3FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'সর্বমোট নিট ERP ও কর হিসাব',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: PartnerTheme.primaryIndigo,
                              ),
                            ),
                            Text(
                              PartnerFinanceService.formatTaka(netErpBalance),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: PartnerTheme.primaryIndigo,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Combined Total Summary Footer Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF064E3B).withValues(alpha: 0.3)
                      : const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: PartnerTheme.primaryEmerald.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ব্যবসার সর্বমোট সমন্বিত স্থিতি',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF065F46),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'সর্বমোট অ্যাকাউন্ট + নিট ERP সম্পদ',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF047857),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      PartnerFinanceService.formatTaka(grandBusinessWorth),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: PartnerTheme.primaryEmerald,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _heroBanner({
    required List<Color> gradient,
    required String title,
    required double amount,
    required String sub1,
    required String sub2,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gradient),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFFE0E7FF),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            PartnerFinanceService.formatTaka(amount),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  sub1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  sub2,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildTxPreviewList(
    List<LedgerTransaction> list,
    bool isPositive,
  ) {
    final col = isPositive
        ? PartnerTheme.primaryEmerald
        : PartnerTheme.dangerRose;
    return [
      Text(
        'সাম্প্রতিক লেনদেন (${PartnerFinanceService.toBn(list.length)})',
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      ...list
          .take(10)
          .map(
            (t) => Card(
              margin: const EdgeInsets.only(bottom: 7),
              child: ListTile(
                dense: true,
                title: Text(
                  t.customerName,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${t.note} • ${PartnerFinanceService.accountTypeLabel(t.accountType)}',
                  style: const TextStyle(fontSize: 10.5),
                ),
                trailing: Text(
                  '${isPositive ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: col,
                  ),
                ),
              ),
            ),
          ),
    ];
  }

  Widget _rowItem(
    String title,
    String val,
    Color col, {
    bool boldLabel = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: boldLabel ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          Text(
            val,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: col,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountRow {
  final String name;
  final double balance;
  const _AccountRow({required this.name, required this.balance});
}

class _MonthlySnapshot {
  final String periodLabel;
  final double income;
  final double sales;
  final double expenses;
  final int invoiceCount;
  final List<_AccountRow> accounts;
  final double accountTotal;
  final double receivables;
  final double payables;
  final double stockValue;
  final double drawings;
  final double vat;
  final double revenue;
  final double cogs;
  final double operatingExpenses;
  final Map<String, double> incomeByCategory;
  final Map<String, double> expenseByCategory;
  final double paidSales;
  final double dueSales;

  const _MonthlySnapshot({
    required this.periodLabel,
    required this.income,
    required this.sales,
    required this.expenses,
    required this.invoiceCount,
    required this.accounts,
    required this.accountTotal,
    required this.receivables,
    required this.payables,
    required this.stockValue,
    required this.drawings,
    required this.vat,
    this.revenue = 0,
    this.cogs = 0,
    this.operatingExpenses = 0,
    this.incomeByCategory = const {},
    this.expenseByCategory = const {},
    this.paidSales = 0,
    this.dueSales = 0,
  });

  /// Revenue - COGS - operating expenses (never sales - all cash out).
  double get netProfit => revenue - cogs - operatingExpenses;
  double get grossProfit => revenue - cogs;
}

/// Dedicated Profit, Loss & VAT Bar-Chart Report Page with Search Bar & PDF/Excel Export.
class _ProfitLossChartReportPage extends StatefulWidget {
  final _MonthlySnapshot snap;
  final List<LedgerTransaction> transactions;
  final String periodLabel;

  const _ProfitLossChartReportPage({
    required this.snap,
    required this.transactions,
    required this.periodLabel,
  });

  @override
  State<_ProfitLossChartReportPage> createState() =>
      _ProfitLossChartReportPageState();
}

class _ProfitLossChartReportPageState
    extends State<_ProfitLossChartReportPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _export({required bool isExcel}) async {
    final snap = widget.snap;
    String m(double v) => v.toStringAsFixed(2);
    final rows = <List<String>>[
      ['মোট বিক্রি', m(snap.sales)],
      ['মোট আয়', m(snap.income)],
      ['মোট ব্যয়', m(snap.expenses)],
      ['পণ্যের খরচ (COGS)', m(snap.cogs)],
      ['নিট লাভ', m(snap.netProfit)],
      ['ভ্যাট (৫%)', m(snap.vat)],
      ['পাওনা', m(snap.receivables)],
      ['দেনা', m(snap.payables)],
    ];
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'লাভ-লোকসান রিপোর্ট (${widget.periodLabel})',
          headers: const ['খাত', 'পরিমাণ (৳)'], rows: rows,
          filePrefix: 'priyodeal-profit-loss');
      } else {
        await ReportExport.sharePdf(
          title: 'লাভ-লোকসান রিপোর্ট (${widget.periodLabel})',
          headers: const ['খাত', 'পরিমাণ (৳)'], rows: rows,
          filePrefix: 'priyodeal-profit-loss');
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

    final s = widget.snap;
    final chartBars = [
      (label: 'মোট বিক্রি', val: s.sales, color: PartnerTheme.primaryBlue),
      (label: 'মোট আয়', val: s.income, color: PartnerTheme.primaryEmerald),
      (label: 'মোট ব্যয়', val: s.expenses, color: PartnerTheme.dangerRose),
      (
        label: 'নিট লাভ',
        val: s.netProfit.clamp(0.0, double.infinity),
        color: PartnerTheme.primaryIndigo,
      ),
      (label: 'ভ্যাট (৫%)', val: s.vat, color: PartnerTheme.warningAmber),
    ];
    final maxVal = chartBars.fold<double>(1.0, (m, e) => e.val > m ? e.val : m);

    final q = _searchQuery.trim().toLowerCase();
    final filtered = widget.transactions.where((t) {
      if (q.isEmpty) return true;
      return t.customerName.toLowerCase().contains(q) ||
          t.id.toLowerCase().contains(q) ||
          t.note.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'লাভ-লোকসান রিপোর্ট (${widget.periodLabel})',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.picture_as_pdf_outlined,
              color: PartnerTheme.dangerRose,
            ),
            tooltip: 'PDF ডাউনলোড',
            onPressed: () => _export(isExcel: false),
          ),
          IconButton(
            icon: const Icon(
              Icons.table_chart_outlined,
              color: PartnerTheme.primaryEmerald,
            ),
            tooltip: 'Excel ডাউনলোড',
            onPressed: () => _export(isExcel: true),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search Bar (ক্রেতা বা ইনভয়েস খুঁজুন)
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              decoration: InputDecoration(
                hintText: 'ক্রেতার নাম, বিবরণ বা ইনভয়েস নম্বর খুঁজুন...',
                hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 19,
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
            const SizedBox(height: 14),

            // Visual Bar Chart Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'আর্থিক চার্ট বিশ্লেষণ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: PartnerTheme.primaryIndigo.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          widget.periodLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: PartnerTheme.primaryIndigo,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 170,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: chartBars.map((b) {
                        final ratio = (b.val / maxVal).clamp(0.06, 1.0);
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  PartnerFinanceService.formatTaka(b.val),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: b.color,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 350),
                                  height: 115 * ratio,
                                  width: 28,
                                  decoration: BoxDecoration(
                                    color: b.color,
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
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            Text(
              'লেনদেনের তালিকা (${PartnerFinanceService.toBn(filtered.length)}টি)',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            if (filtered.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'কোনো লেনদেন পাওয়া যায়নি',
                    style: TextStyle(color: mutedCol),
                  ),
                ),
              )
            else
              ...filtered.map((t) {
                final isPos = t.type == TransactionType.cashIn;
                return Card(
                  margin: const EdgeInsets.only(bottom: 7),
                  child: ListTile(
                    dense: true,
                    title: Text(
                      t.customerName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${t.id} • ${t.note}',
                      style: const TextStyle(fontSize: 10.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Text(
                      '${isPos ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: isPos
                            ? PartnerTheme.primaryEmerald
                            : PartnerTheme.dangerRose,
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
