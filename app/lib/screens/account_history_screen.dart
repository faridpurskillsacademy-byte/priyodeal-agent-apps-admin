import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

class AccountHistoryScreen extends StatefulWidget {
  final String accountType; // 'all', 'cash', 'bank', 'mfs'

  const AccountHistoryScreen({super.key, required this.accountType});

  @override
  State<AccountHistoryScreen> createState() => _AccountHistoryScreenState();
}

class _AccountHistoryScreenState extends State<AccountHistoryScreen> {
  String _datePreset = 'all'; // all, today, yesterday, week, month, custom
  String _flowFilter = 'all'; // all, in, out
  DateTimeRange? _customRange;

  String get _screenTitle {
    switch (widget.accountType) {
      case 'all':
        return 'মোট ব্যালেন্স রিপোর্ট';
      case 'bank':
        return 'ব্যাংক হিসাব ও হিস্ট্রি';
      case 'mfs':
        return 'মোবাইল ব্যাংকিং হিস্ট্রি';
      default:
        return 'ক্যাশ (হাতে নগদ) হিস্ট্রি';
    }
  }

  List<Color> get _heroGradient {
    switch (widget.accountType) {
      case 'all':
        return const [Color(0xFF0A3D7A), Color(0xFF1D4ED8)];
      case 'bank':
        return const [Color(0xFF052668), Color(0xFF0057FF)];
      case 'mfs':
        return const [Color(0xFF0F2958), Color(0xFF0284C7)];
      default:
        return const [Color(0xFF0C2340), Color(0xFF173A64)];
    }
  }

  IconData get _accountIcon {
    switch (widget.accountType) {
      case 'all':
        return Icons.assessment_rounded;
      case 'bank':
        return Icons.account_balance_outlined;
      case 'mfs':
        return Icons.phone_android_rounded;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }

  void _exportReport(List<LedgerTransaction> list, double totalIn, double totalOut, {required bool isExcel}) {
    final buf = StringBuffer();
    if (isExcel) {
      buf.writeln('তারিখ,বিবরণ,মাধ্যম,ধরন,পরিমাণ');
      for (final t in list) {
        final typeLabel = t.type == TransactionType.cashIn ? 'জমা' : 'খরচ';
        buf.writeln('${PartnerFinanceService.formatBnDate(t.timestamp)},${t.customerName},${PartnerFinanceService.accountTypeLabel(t.accountType)},$typeLabel,${t.amount.toStringAsFixed(0)}');
      }
    } else {
      buf.writeln('$_screenTitle ($_activePeriodLabel)');
      buf.writeln('মোট এন্ট্রি: ${PartnerFinanceService.toBn(list.length)}টি');
      buf.writeln('মোট জমা: ${PartnerFinanceService.formatTaka(totalIn)}');
      buf.writeln('মোট খরচ: ${PartnerFinanceService.formatTaka(totalOut)}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isExcel
              ? '$_screenTitle ($_activePeriodLabel) — Excel (.csv) ফাইল ডাউনলোডের জন্য প্রস্তুত!'
              : 'PDF রিপোর্টের API এখনো আসেনি (API pending)',
        ),
        backgroundColor: isExcel ? PartnerTheme.primaryEmerald : PartnerTheme.primaryBlue,
      ),
    );
  }

  String _formatPct(double pct) {
    final absVal = pct.abs();
    final whole = absVal.truncate();
    final tenth = ((absVal - whole) * 10).round().clamp(0, 9);
    final sign = pct >= 0 ? '+' : '-';
    return '$sign${PartnerFinanceService.toBn(whole)}.${PartnerFinanceService.toBn(tenth)}%';
  }

  String get _activePeriodLabel {
    switch (_datePreset) {
      case 'today':
        return 'আজ';
      case 'yesterday':
        return 'গতকাল';
      case 'week':
        return 'গত ৭ দিন';
      case 'month':
        return 'এই মাস';
      case 'custom':
        if (_customRange != null) {
          return '${PartnerFinanceService.formatBnDate(_customRange!.start)} - ${PartnerFinanceService.formatBnDate(_customRange!.end)}';
        }
        return 'নির্দিষ্ট তারিখ';
      default:
        return 'সব তারিখ';
    }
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
          final s = DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day);
          final e = DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day, 23, 59, 59, 999);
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
      initialDateRange: _customRange ?? DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
      helpText: 'তারিখ অনুযায়ী হিস্ট্রি ফিল্টার',
      confirmText: 'ফিল্টার করুন',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _datePreset = 'custom';
      });
    }
  }

  void _openAddAccountTxSheet() {
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    bool isDeposit = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${PartnerFinanceService.accountTypeLabel(widget.accountType)} — নতুন লেনদেন',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('জমা / আয় (+)')),
                      selected: isDeposit,
                      selectedColor: PartnerTheme.primaryEmerald.withValues(alpha: 0.2),
                      onSelected: (_) => setSheetState(() => isDeposit = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('খরচ / উত্তোলন (-)')),
                      selected: !isDeposit,
                      selectedColor: PartnerTheme.dangerRose.withValues(alpha: 0.2),
                      onSelected: (_) => setSheetState(() => isDeposit = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'বিবরণ (যেমন: নগদ জমা / দোকান খরচ)', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'টাকার পরিমাণ (৳)', prefixText: '৳ ', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  backgroundColor: isDeposit ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                ),
                onPressed: () async {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (amt <= 0) return;
                  await PartnerFinanceService.addAccountEntry(
                    accountType: widget.accountType,
                    title: titleCtrl.text.trim().isEmpty
                        ? (isDeposit ? 'হিসাব জমা' : 'হিসাব খরচ')
                        : titleCtrl.text.trim(),
                    amount: amt,
                    isDeposit: isDeposit,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  setState(() {});
                },
                child: const Text('সংরক্ষণ করুন'),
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

    final now = DateTime.now();
    final bounds = _resolveDateBounds(now);

    // Strictly ONLY this accountType's transactions (or all cash/bank/mfs when 'all')
    final allAccountTxs = PartnerFinanceService.transactions
        .where((t) => widget.accountType == 'all'
            ? (t.accountType == 'cash' || t.accountType == 'bank' || t.accountType == 'mfs')
            : t.accountType == widget.accountType)
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final dateFilteredTxs = allAccountTxs.where((t) {
      if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
      if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
      return true;
    }).toList();

    final visibleTxs = dateFilteredTxs.where((t) {
      if (_flowFilter == 'in') return t.type == TransactionType.cashIn;
      if (_flowFilter == 'out') return t.type != TransactionType.cashIn;
      return true;
    }).toList();

    // Balance & Period Analytics Math
    final currentBalance = widget.accountType == 'all'
        ? PartnerFinanceService.totalBalance
        : PartnerFinanceService.balanceByType(widget.accountType);

    double afterRangeNet = 0;
    if (bounds.end != null) {
      for (final t in allAccountTxs) {
        if (t.timestamp.isAfter(bounds.end!)) {
          afterRangeNet += t.type == TransactionType.cashIn ? t.amount : -t.amount;
        }
      }
    }
    final endingBalance = currentBalance - afterRangeNet;

    final inTxs = dateFilteredTxs.where((t) => t.type == TransactionType.cashIn).toList();
    final outTxs = dateFilteredTxs.where((t) => t.type != TransactionType.cashIn).toList();

    final periodIn = inTxs.fold(0.0, (s, t) => s + t.amount);
    final periodOut = outTxs.fold(0.0, (s, t) => s + t.amount);
    final periodNet = periodIn - periodOut;
    final openingBalance = endingBalance - periodNet;

    final avgDeposit = inTxs.isEmpty ? 0.0 : periodIn / inTxs.length;
    final avgExpense = outTxs.isEmpty ? 0.0 : periodOut / outTxs.length;

    final double cashFlowPct;
    if (openingBalance > 0) {
      cashFlowPct = (periodNet / openingBalance) * 100;
    } else if (periodNet != 0) {
      cashFlowPct = periodNet > 0 ? 100.0 : -100.0;
    } else {
      cashFlowPct = 0.0;
    }

    // Current Calendar Month Growth Analytics
    final monthTxs = allAccountTxs.where((t) => t.timestamp.year == now.year && t.timestamp.month == now.month).toList();
    final monthIn = monthTxs.where((t) => t.type == TransactionType.cashIn).fold(0.0, (s, t) => s + t.amount);
    final monthOut = monthTxs.where((t) => t.type != TransactionType.cashIn).fold(0.0, (s, t) => s + t.amount);
    final monthNet = monthIn - monthOut;
    final monthOpening = currentBalance - monthNet;
    final monthPct = monthOpening > 0 ? (monthNet / monthOpening) * 100 : (monthNet != 0 ? 100.0 : 0.0);

    return Scaffold(
      appBar: AppBar(
        title: Text(_screenTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
            tooltip: 'PDF ডাউনলোড',
            onPressed: () => _exportReport(visibleTxs, periodIn, periodOut, isExcel: false),
          ),
          IconButton(
            icon: const Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
            tooltip: 'Excel ডাউনলোড',
            onPressed: () => _exportReport(visibleTxs, periodIn, periodOut, isExcel: true),
          ),
          if (widget.accountType != 'all')
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded),
              tooltip: 'নতুন লেনদেন যোগ',
              onPressed: _openAddAccountTxSheet,
            ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Dedicated Account Hero Card (Total Balance, Opening Balance, Cash Flow % Growth)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _heroGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [BoxShadow(color: Color(0x28052668), blurRadius: 14, offset: Offset(0, 6))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                        child: Icon(_accountIcon, color: Colors.white, size: 17),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          PartnerFinanceService.accountTypeLabel(widget.accountType),
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: periodNet >= 0
                              ? PartnerTheme.primaryEmerald.withValues(alpha: 0.28)
                              : PartnerTheme.dangerRose.withValues(alpha: 0.30),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              periodNet >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'ক্যাশ ফ্লো ${_formatPct(cashFlowPct)}',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('মোট ব্যালেন্স', style: TextStyle(color: Colors.white60, fontSize: 11.5)),
                  const SizedBox(height: 2),
                  Text(
                    PartnerFinanceService.formatTaka(endingBalance),
                    style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('শুরুর ব্যালেন্স', style: TextStyle(color: Colors.white60, fontSize: 10.5)),
                              const SizedBox(height: 3),
                              Text(
                                PartnerFinanceService.formatTaka(openingBalance),
                                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 28, color: Colors.white24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('এই মাসে বৃদ্ধি / ফ্লো', style: TextStyle(color: Colors.white60, fontSize: 10.5)),
                              const SizedBox(height: 3),
                              Text(
                                '${monthNet >= 0 ? '+' : '-'}${PartnerFinanceService.formatTaka(monthNet.abs())} (${_formatPct(monthPct)})',
                                style: TextStyle(
                                  color: monthNet >= 0 ? const Color(0xFF6EE7B7) : const Color(0xFFFDA4AF),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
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
            const SizedBox(height: 14),

            // 2. Clean 3-Option Period Bar: আজ | এই মাস | তারিখ ফিল্টার
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _datePreset = _datePreset == 'today' ? 'all' : 'today'),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _datePreset == 'today' ? PartnerTheme.primaryBlue : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'আজ',
                          style: TextStyle(
                            fontSize: 12.5,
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
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _datePreset == 'month' ? PartnerTheme.primaryBlue : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'এই মাস',
                          style: TextStyle(
                            fontSize: 12.5,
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
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                        decoration: BoxDecoration(
                          color: _datePreset == 'custom' ? PartnerTheme.primaryBlue : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.date_range_rounded,
                              size: 15,
                              color: _datePreset == 'custom' ? Colors.white : PartnerTheme.primaryBlue,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                _datePreset == 'custom' ? _activePeriodLabel : 'তারিখ ফিল্টার',
                                style: TextStyle(
                                  fontSize: 12,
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
            const SizedBox(height: 14),

            // 3. Complete Account Analytics 2x2 Grid (মোট জমা & গড় জমা, মোট খরচ & গড় খরচ, লেনদেনের সংখ্যা, ক্যাশ ফ্লো পরিবর্তন)
            Row(
              children: [
                const Text('হিসাবের পূর্ণ বিবরণ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Expanded(child: Divider(color: borderCol)),
              ],
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.52,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _metricCard(
                  cardBg: cardBg,
                  borderCol: borderCol,
                  icon: Icons.south_west_rounded,
                  accent: PartnerTheme.primaryEmerald,
                  label: 'মোট জমা (${PartnerFinanceService.toBn(inTxs.length)}টি)',
                  value: '+${PartnerFinanceService.formatTaka(periodIn)}',
                  subLabel: 'গড় জমা: ${PartnerFinanceService.formatTaka(avgDeposit)}',
                ),
                _metricCard(
                  cardBg: cardBg,
                  borderCol: borderCol,
                  icon: Icons.north_east_rounded,
                  accent: PartnerTheme.dangerRose,
                  label: 'মোট খরচ (${PartnerFinanceService.toBn(outTxs.length)}টি)',
                  value: '-${PartnerFinanceService.formatTaka(periodOut)}',
                  subLabel: 'গড় খরচ: ${PartnerFinanceService.formatTaka(avgExpense)}',
                ),
                _metricCard(
                  cardBg: cardBg,
                  borderCol: borderCol,
                  icon: Icons.swap_vert_rounded,
                  accent: PartnerTheme.primaryBlue,
                  label: 'মোট লেনদেন হয়েছে',
                  value: '${PartnerFinanceService.toBn(dateFilteredTxs.length)} টি',
                  subLabel: '${PartnerFinanceService.toBn(inTxs.length)} জমা • ${PartnerFinanceService.toBn(outTxs.length)} খরচ',
                ),
                _metricCard(
                  cardBg: cardBg,
                  borderCol: borderCol,
                  icon: periodNet >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                  accent: periodNet >= 0 ? const Color(0xFF0D9488) : const Color(0xFFD97706),
                  label: 'নেট ক্যাশ ফ্লো',
                  value: '${periodNet >= 0 ? '+' : '-'}${PartnerFinanceService.formatTaka(periodNet.abs())}',
                  subLabel: 'হার: ${_formatPct(cashFlowPct)}',
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 4. Account-Only History Header & Flow Type Chips
            Row(
              children: [
                Expanded(
                  child: Text(
                    'লেনদেনের হিস্ট্রি (${PartnerFinanceService.toBn(visibleTxs.length)}টি)',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                ),
                _flowChip('all', 'সব', borderCol),
                const SizedBox(width: 5),
                _flowChip('in', 'জমা', borderCol),
                const SizedBox(width: 5),
                _flowChip('out', 'খরচ', borderCol),
              ],
            ),
            const SizedBox(height: 10),

            if (visibleTxs.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    Icon(Icons.event_busy_rounded, size: 34, color: mutedCol),
                    const SizedBox(height: 8),
                    Text('এই তারিখে কোনো লেনদেন নেই', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: mutedCol)),
                    if (_datePreset != 'all' || _flowFilter != 'all') ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => setState(() {
                          _datePreset = 'all';
                          _flowFilter = 'all';
                        }),
                        child: const Text('সব তারিখ দেখুন'),
                      ),
                    ],
                  ],
                ),
              )
            else
              ...visibleTxs.map((t) {
                final isIn = t.type == TransactionType.cashIn;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: (isIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose).withValues(alpha: 0.13),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                            size: 16,
                            color: isIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.customerName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text('${t.note} • ${t.branchName}', style: TextStyle(fontSize: 10.5, color: mutedCol), overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text(
                                PartnerFinanceService.formatBnDateTime(t.timestamp),
                                style: const TextStyle(fontSize: 10, color: PartnerTheme.primaryBlue, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${isIn ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: isIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _flowChip(String id, String label, Color borderCol) {
    final sel = _flowFilter == id;
    return InkWell(
      onTap: () => setState(() => _flowFilter = id),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: sel ? PartnerTheme.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? PartnerTheme.primaryBlue : borderCol),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : Colors.grey),
        ),
      ),
    );
  }

  Widget _metricCard({
    required Color cardBg,
    required Color borderCol,
    required IconData icon,
    required Color accent,
    required String label,
    required String value,
    required String subLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: accent.withValues(alpha: 0.14),
                child: Icon(icon, size: 13, color: accent),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: accent), overflow: TextOverflow.ellipsis),
          Text(subLabel, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
