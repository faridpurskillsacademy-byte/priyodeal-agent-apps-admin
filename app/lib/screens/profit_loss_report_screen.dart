import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import 'invoice_voucher_screen.dart';

/// Profit & Loss Report ("লাভ ক্ষতি রিপোর্ট") matching the 2-screen layout:
/// - Main screen: < > date stepper + দিন/মাস/বছর/সব সময়/কাস্টম tabs,
///   বেচা-বিক্রির লাভ (with "বিস্তারিত দেখুন →"), অন্যান্য আয় (strictly excluding
///   sales & principal due collections), অন্যান্য খরচ, and সর্বমোট লাভ.
/// - Detail screen: per-invoice sales & profit breakdown + PDF/Excel download.
class ProfitLossReportScreen extends StatefulWidget {
  const ProfitLossReportScreen({super.key});

  @override
  State<ProfitLossReportScreen> createState() => _ProfitLossReportScreenState();
}

class _ProfitLossReportScreenState extends State<ProfitLossReportScreen> {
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

  String _bn2(int n) => PartnerFinanceService.toBn(n).padLeft(2, '০');

  String _fmtBnDate(DateTime d) =>
      '${_bn2(d.day)} ${_bnMonths[d.month - 1]}, ${PartnerFinanceService.toBn(d.year % 100)}';

  String get _rangeHeaderText {
    switch (_mode) {
      case 'day':
        return _fmtBnDate(_anchor);
      case 'month':
        final first = DateTime(_anchor.year, _anchor.month, 1);
        final last = DateTime(_anchor.year, _anchor.month + 1, 0);
        return '${_fmtBnDate(first)} - ${_fmtBnDate(last)}';
      case 'year':
        return 'জানুয়ারি - ডিসেম্বর, ${PartnerFinanceService.toBn(_anchor.year)}';
      case 'custom':
        if (_customRange == null) return 'কাস্টম তারিখ';
        return '${_fmtBnDate(_customRange!.start)} - ${_fmtBnDate(_customRange!.end)}';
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

  /// Strict Other Income for P&L:
  /// Excludes regular sales (already in বেচা-বিক্রি) AND excludes principal due
  /// collections (বাকি আদায় / ক্যাশ জমা) because collecting principal money is NOT profit!
  bool _isTrueOtherIncome(LedgerTransaction t) {
    if (!PartnerFinanceService.isStrictIncome(t)) return false;
    final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
    if (txt.contains('বিক্র') ||
        txt.contains('sale') ||
        txt.contains('pos') ||
        txt.contains('আদায়') ||
        txt.contains('আদায়') ||
        txt.contains('বাকি') ||
        txt.contains('collection') ||
        txt.contains('due') ||
        txt.contains('জমা') ||
        t.id.startsWith('INV-')) {
      return false;
    }
    return true;
  }

  double _invoiceProfit(BusinessSaleInvoice inv) {
    final rev = inv.subtotal - inv.discount;
    final cogs = PartnerFinanceService.cogsFor([inv]);
    return rev - cogs - inv.deliveryCharge;
  }

  Future<void> _exportSummary({
    required double totalSales,
    required double totalCogs,
    required double totalDelivery,
    required double salesProfit,
    required double otherIncome,
    required double grossProfit,
    required double totalExpenses,
    required double netProfit,
    required double totalVat,
    required bool isExcel,
  }) async {
    final rows = <List<String>>[
      ['বেচা-বিক্রি', PartnerFinanceService.formatTaka(totalSales)],
      ['পণ্যের ক্রয়মূল্য (-)', PartnerFinanceService.formatTaka(totalCogs)],
      ['ডেলিভারি চার্জ (-)', PartnerFinanceService.formatTaka(totalDelivery)],
      ['বেচা-বিক্রির লাভ', PartnerFinanceService.formatTaka(salesProfit)],
      ['অন্যান্য আয় (+)', PartnerFinanceService.formatTaka(otherIncome)],
      ['মোট লাভ (Gross Profit)', PartnerFinanceService.formatTaka(grossProfit)],
      ['মোট খরচ (-)', PartnerFinanceService.formatTaka(totalExpenses)],
      if (totalVat > 0) ['ভ্যাট (VAT)', PartnerFinanceService.formatTaka(totalVat)],
      ['নিট লাভ (Net Profit)', PartnerFinanceService.formatTaka(netProfit)],
    ];
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'লাভ ক্ষতি রিপোর্ট (${PartnerFinanceService.activeOutletName})',
          subtitle: _rangeHeaderText,
          headers: const ['বিবরণ', 'পরিমাণ (৳)'],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'লাভ ক্ষতি রিপোর্ট (${PartnerFinanceService.activeOutletName})',
          subtitle: _rangeHeaderText,
          headers: const ['বিবরণ', 'পরিমাণ (৳)'],
          rows: rows,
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

  Widget _dateStepperAndTabs({
    required Color cardBg,
    required Color borderCol,
  }) {
    final canStep = _mode == 'day' || _mode == 'month' || _mode == 'year';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: PartnerTheme.primaryBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: canStep ? () => _stepAnchor(-1) : null,
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: canStep ? Colors.white : Colors.white30,
                    size: 26,
                  ),
                ),
                Expanded(
                  child: Text(
                    _rangeHeaderText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: canStep ? () => _stepAnchor(1) : null,
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: canStep ? Colors.white : Colors.white30,
                    size: 26,
                  ),
                ),
              ],
            ),
          ),
        ),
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final surfaceCard = isDark ? const Color(0xFF151E32) : const Color(0xFFF1F5F9);
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE2E8F0);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final activeInvs = PartnerFinanceService.activeInvoices
        .where((i) => _matchesPeriod(i.date))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final periodTxs = PartnerFinanceService.transactions
        .where((t) => _matchesPeriod(t.timestamp))
        .toList();

    final totalSales = PartnerFinanceService.revenueFor(activeInvs);
    final totalCogs = PartnerFinanceService.cogsFor(activeInvs);
    final totalDelivery = activeInvs.fold(0.0, (s, i) => s + i.deliveryCharge);
    final totalDue = activeInvs.fold(0.0, (s, i) => s + i.dueAmount);
    final totalVat = activeInvs.fold(0.0, (s, i) => s + i.vatAmount);
    final salesProfit = totalSales - totalCogs - totalDelivery;

    final otherIncome = periodTxs
        .where(_isTrueOtherIncome)
        .fold(0.0, (s, t) => s + t.amount);
    final totalExpenses = periodTxs
        .where(PartnerFinanceService.isOperatingExpense)
        .fold(0.0, (s, t) => s + t.amount);

    final grossProfit = salesProfit + otherIncome;
    final netProfit = grossProfit - totalExpenses;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'লাভ ক্ষতি রিপোর্ট',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          PopupMenuButton<bool>(
            tooltip: 'রিপোর্ট ডাউনলোড',
            icon: const Icon(Icons.download_rounded),
            onSelected: (isExcel) => _exportSummary(
              totalSales: totalSales,
              totalCogs: totalCogs,
              totalDelivery: totalDelivery,
              salesProfit: salesProfit,
              otherIncome: otherIncome,
              grossProfit: grossProfit,
              totalExpenses: totalExpenses,
              netProfit: netProfit,
              totalVat: totalVat,
              isExcel: isExcel,
            ),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: false,
                child: ListTile(
                  leading: Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
                  title: Text('PDF ডাউনলোড'),
                ),
              ),
              PopupMenuItem(
                value: true,
                child: ListTile(
                  leading: Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
                  title: Text('Excel ডাউনলোড'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _dateStepperAndTabs(cardBg: cardBg, borderCol: borderCol),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text(
                        'পণ্য সম্পর্কে বিস্তারিত',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                      Text(
                        'মোট',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 16, color: borderCol),

                  Text(
                    'বেচা-বিক্রির লাভ',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: mutedCol,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 1. Sales Profit Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      children: [
                        _rowLine(
                          'বেচা-বিক্রি',
                          PartnerFinanceService.formatTaka(totalSales),
                          mutedCol: mutedCol,
                          boldVal: true,
                        ),
                        const SizedBox(height: 8),
                        _rowLine(
                          'পণ্যের ক্রয়মূল্য',
                          '(-) ${PartnerFinanceService.formatTaka(totalCogs)}',
                          mutedCol: mutedCol,
                        ),
                        const SizedBox(height: 8),
                        _rowLine(
                          'ডেলিভারি চার্জ',
                          '(-) ${PartnerFinanceService.formatTaka(totalDelivery)}',
                          mutedCol: mutedCol,
                        ),
                        Divider(height: 20, color: borderCol),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'বেচা-বিক্রির লাভ',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${salesProfit >= 0 ? '(+)' : '(-)'} ${PartnerFinanceService.formatTaka(salesProfit.abs())}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: salesProfit >= 0
                                        ? PartnerTheme.primaryEmerald
                                        : PartnerTheme.dangerRose,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '(বাকি) ${PartnerFinanceService.formatTaka(totalDue)}',
                                  style: TextStyle(fontSize: 11.5, color: mutedCol),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => _SalesProfitDetailPage(
                                  invoices: activeInvs,
                                  rangeHeader: _rangeHeaderText,
                                  salesProfit: salesProfit,
                                  totalDue: totalDue,
                                  profitOf: _invoiceProfit,
                                ),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PartnerTheme.primaryBlue,
                            side: const BorderSide(color: PartnerTheme.primaryBlue, width: 1.2),
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'বিস্তারিত দেখুন',
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                              ),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 18),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Other Income (Strictly excluding sales & principal collections)
                  Text(
                    'অন্যান্য আয়',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: mutedCol),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'মোট আয় (অন্যান্য)',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '(+) ${PartnerFinanceService.formatTaka(otherIncome)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.primaryEmerald,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. Other Expenses
                  Text(
                    'অন্যান্য খরচ',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: mutedCol),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'মোট খরচ',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '(-) ${PartnerFinanceService.formatTaka(totalExpenses)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.dangerRose,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (totalVat > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: surfaceCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderCol),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'মোট ভ্যাট (VAT)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            PartnerFinanceService.formatTaka(totalVat),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // 4. Gross Profit & Net Profit Card (মোট লাভ + নিট লাভ আলাদাভাবে)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (netProfit >= 0
                                ? PartnerTheme.primaryEmerald
                                : PartnerTheme.dangerRose)
                            .withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'মোট লাভ (Gross Profit)',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                  ),
                                  Text(
                                    'বেচা-বিক্রির লাভ + অন্যান্য আয় (বাকি আদায় বাদে)',
                                    style: TextStyle(fontSize: 10.5, color: mutedCol),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              PartnerFinanceService.formatTaka(grossProfit),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                        Divider(height: 18, color: borderCol),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    netProfit >= 0 ? 'নিট লাভ (Net Profit)' : 'নিট ক্ষতি (Net Loss)',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: netProfit >= 0
                                          ? PartnerTheme.primaryEmerald
                                          : PartnerTheme.dangerRose,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'মোট লাভ - মোট খরচ',
                                    style: TextStyle(fontSize: 11, color: mutedCol),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              PartnerFinanceService.formatTaka(netProfit),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: netProfit >= 0
                                    ? PartnerTheme.primaryEmerald
                                    : PartnerTheme.dangerRose,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowLine(
    String label,
    String value, {
    required Color mutedCol,
    bool boldVal = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 13, color: mutedCol, fontWeight: FontWeight.w600),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: boldVal ? FontWeight.w700 : FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Detail screen opened from "বিস্তারিত দেখুন →" showing per-invoice sales & profit.
class _SalesProfitDetailPage extends StatelessWidget {
  final List<BusinessSaleInvoice> invoices;
  final String rangeHeader;
  final double salesProfit;
  final double totalDue;
  final double Function(BusinessSaleInvoice) profitOf;

  const _SalesProfitDetailPage({
    required this.invoices,
    required this.rangeHeader,
    required this.salesProfit,
    required this.totalDue,
    required this.profitOf,
  });

  static const List<String> _enShortMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _fmtDateTime(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    final ss = d.second.toString().padLeft(2, '0');
    return '$dd ${_enShortMonths[d.month - 1]} ${d.year}, $hh:$mm:$ss';
  }

  Future<void> _export(BuildContext context, {required bool isExcel}) async {
    final rows = invoices.map((inv) {
      final prof = profitOf(inv);
      return [
        '#${inv.invoiceNo}',
        _fmtDateTime(inv.date),
        PartnerFinanceService.formatTaka(inv.total),
        PartnerFinanceService.formatTaka(prof),
      ];
    }).toList();
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'বেচা-বিক্রির লাভ বিস্তারিত (${PartnerFinanceService.activeOutletName})',
          subtitle: '$rangeHeader • মোট বিল: ${invoices.length}টি',
          headers: const ['রিসিপ্ট', 'তারিখ', 'পণ্য বিক্রি', 'লাভ'],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'বেচা-বিক্রির লাভ বিস্তারিত (${PartnerFinanceService.activeOutletName})',
          subtitle: '$rangeHeader • মোট বিল: ${invoices.length}টি',
          headers: const ['রিসিপ্ট', 'তারিখ', 'পণ্য বিক্রি', 'লাভ'],
          rows: rows,
        );
      }
    } catch (e) {
      if (!context.mounted) return;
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

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'লাভ ক্ষতি রিপোর্ট',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          PopupMenuButton<bool>(
            tooltip: 'রিপোর্ট ডাউনলোড',
            icon: const Icon(Icons.download_rounded),
            onSelected: (isExcel) => _export(context, isExcel: isExcel),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: false,
                child: ListTile(
                  leading: Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
                  title: Text('PDF ডাউনলোড'),
                ),
              ),
              PopupMenuItem(
                value: true,
                child: ListTile(
                  leading: Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
                  title: Text('Excel ডাউনলোড'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            padding: const EdgeInsets.all(14),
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'বেচা-বিক্রির লাভ',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rangeHeader,
                      style: TextStyle(fontSize: 11, color: mutedCol),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      PartnerFinanceService.formatTaka(salesProfit),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: salesProfit >= 0
                            ? PartnerTheme.primaryEmerald
                            : PartnerTheme.dangerRose,
                      ),
                    ),
                    Text(
                      '(বাকি) ${PartnerFinanceService.formatTaka(totalDue)}',
                      style: TextStyle(fontSize: 11, color: mutedCol),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: invoices.isEmpty
                ? Center(
                    child: Text(
                      'এই সময়ে কোনো বিক্রির বিল নেই',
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
                      final prof = profitOf(inv);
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
                            color: cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderCol),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  '#${inv.invoiceNo}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: mutedCol,
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'পণ্য বিক্রিঃ ${PartnerFinanceService.formatTaka(inv.total)}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'সর্বমোট লাভ: ${PartnerFinanceService.formatTaka(prof)}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: prof >= 0
                                          ? PartnerTheme.primaryEmerald
                                          : PartnerTheme.dangerRose,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _fmtDateTime(inv.date),
                                    style: TextStyle(fontSize: 11, color: mutedCol),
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
