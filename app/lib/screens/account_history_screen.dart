import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';

class AccountHistoryScreen extends StatefulWidget {
  final String accountType; // 'all', 'cash', 'bank', 'mfs'
  final PaymentAccount? account;

  const AccountHistoryScreen({
    super.key,
    required this.accountType,
    this.account,
  });

  @override
  State<AccountHistoryScreen> createState() => _AccountHistoryScreenState();
}

class _AccountHistoryScreenState extends State<AccountHistoryScreen> {
  String _datePreset = 'month'; // day, month, year, custom
  DateTime _anchor = DateTime.now();
  String _flowFilter = 'all'; // all, in, out
  DateTimeRange? _customRange;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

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

  String get _screenTitle {
    if (widget.account != null && widget.account!.name.trim().isNotEmpty) {
      return '${widget.account!.name} হিস্ট্রি ও রিপোর্ট';
    }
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

  Future<void> _exportReport(List<LedgerTransaction> list, double totalIn, double totalOut, {required bool isExcel}) async {
    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title: '$_screenTitle ($_activePeriodLabel)',
        subtitle: 'মোট এন্ট্রি: ${list.length}টি',
        list: list, totalIn: totalIn, totalOut: totalOut,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('ফাইল তৈরি করা যায়নি: $e'),
        backgroundColor: PartnerTheme.dangerRose));
    }
  }

  String get _activePeriodLabel => _rangeHeaderText;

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

  Future<void> _openAddAccountTxSheet() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _AddAccountTransactionPage(accountType: widget.accountType),
      ),
    );
    if (saved == true && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final now = DateTime.now();
    final bounds = _resolveDateBounds(now);

    // Strictly ONLY this account (if specified) or this accountType's transactions
    final specificAcc = widget.account;
    final allAccountTxs = PartnerFinanceService.transactions
        .where((t) {
          final accType = t.accountType.trim().isEmpty ? 'cash' : t.accountType;
          if (specificAcc != null) {
            if (t.accountId != null && t.accountId!.isNotEmpty) {
              return t.accountId == specificAcc.id;
            }
            return accType == specificAcc.type;
          }
          if (widget.accountType == 'all') {
            return accType == 'cash' || accType == 'bank' || accType == 'mfs';
          }
          return accType == widget.accountType;
        })
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final dateFilteredTxs = allAccountTxs.where((t) {
      if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
      if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
      return true;
    }).toList();

    final q = _searchQuery.toLowerCase();
    final visibleTxs = dateFilteredTxs.where((t) {
      if (_flowFilter == 'in' && t.type != TransactionType.cashIn) return false;
      if (_flowFilter == 'out' && t.type == TransactionType.cashIn) return false;
      if (q.isNotEmpty) {
        final hit = t.id.toLowerCase().contains(q) ||
            t.customerName.toLowerCase().contains(q) ||
            t.note.toLowerCase().contains(q) ||
            t.accountType.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList();

    // Balance & Period Analytics Math
    final currentBalance = specificAcc != null
        ? (PartnerFinanceService.accounts
                .where((a) => a.id == specificAcc.id)
                .firstOrNull
                ?.balance ??
            specificAcc.balance)
        : (widget.accountType == 'all'
            ? PartnerFinanceService.totalBalance
            : PartnerFinanceService.balanceByType(widget.accountType));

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

    return Scaffold(
      appBar: AppBar(
        title: Text(_screenTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
            // 1. Ultra-Compact Summary Card (মোট ব্যালেন্স + মোট জমা + মোট খরচ)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _heroGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Color(0x22052668), blurRadius: 8, offset: Offset(0, 3))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(_accountIcon, color: Colors.white70, size: 15),
                          const SizedBox(width: 6),
                          const Text(
                            'মোট ব্যালেন্স',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        PartnerFinanceService.formatTaka(endingBalance),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'মোট জমা',
                                style: TextStyle(color: Colors.white70, fontSize: 10.5),
                              ),
                              Flexible(
                                child: Text(
                                  '+${PartnerFinanceService.formatTaka(periodIn)}',
                                  style: const TextStyle(
                                    color: Color(0xFF6EE7B7),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 18,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          color: Colors.white24,
                        ),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'মোট খরচ',
                                style: TextStyle(color: Colors.white70, fontSize: 10.5),
                              ),
                              Flexible(
                                child: Text(
                                  '-${PartnerFinanceService.formatTaka(periodOut)}',
                                  style: const TextStyle(
                                    color: Color(0xFFFDA4AF),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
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

            // 2. Clean 4-Option Date Filter Row (দিন | মাস | বছর | কাস্টম)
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
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                        decoration: BoxDecoration(
                          color: _datePreset == key ? PartnerTheme.primaryBlue : cardBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _datePreset == key ? PartnerTheme.primaryBlue : borderCol,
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
                                color: _datePreset == key ? Colors.white : PartnerTheme.brandOrange,
                              ),
                              const SizedBox(width: 2),
                            ],
                            Flexible(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _datePreset == key ? Colors.white : null,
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
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              decoration: InputDecoration(
                hintText: 'লেনদেন আইডি, নাম বা বিবরণ খুঁজুন...',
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
                isDense: true,
                filled: true,
                fillColor: cardBg,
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
            const SizedBox(height: 12),

            // 4. Account-Only History Header & Flow Type Chips
            Row(
              children: [
                Expanded(
                  child: Text(
                    'লেনদেনের হিস্ট্রি (${PartnerFinanceService.toBn(visibleTxs.length)}টি)',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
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
                              Text(t.customerName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text('ID: ${t.id} • ${t.note}', style: TextStyle(fontSize: 10.5, color: mutedCol), overflow: TextOverflow.ellipsis),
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
                            fontWeight: FontWeight.w700,
                            color: isIn ? PartnerTheme.primaryBlue : PartnerTheme.brandOrange,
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
}

/// Full-page top-aligned Add Transaction screen for Cash, Bank, and Mobile Banking.
/// Always places Amount FIRST and Note BELOW for both Deposit and Expense/Withdraw,
/// and automatically binds the matching account so the balance updates immediately.
class _AddAccountTransactionPage extends StatefulWidget {
  final String accountType; // 'cash', 'bank', 'mfs'

  const _AddAccountTransactionPage({required this.accountType});

  @override
  State<_AddAccountTransactionPage> createState() => _AddAccountTransactionPageState();
}

class _AddAccountTransactionPageState extends State<_AddAccountTransactionPage> {
  final TextEditingController _amtCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  bool _isDeposit = true;
  bool _saving = false;
  String? _selectedAccountId;

  List<dynamic> get _matchingAccounts =>
      PartnerFinanceService.accounts.where((a) => a.type == widget.accountType).toList();

  @override
  void initState() {
    super.initState();
    final matches = _matchingAccounts;
    if (matches.isNotEmpty) {
      _selectedAccountId = matches.first.id;
    }
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rawAmt = _amtCtrl.text.trim().replaceAll(',', '');
    final amt = double.tryParse(rawAmt) ?? 0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সঠিক টাকার পরিমাণ লিখুন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final accLabel = PartnerFinanceService.accountTypeLabel(widget.accountType);
    final noteText = _noteCtrl.text.trim();
    final title = noteText.isNotEmpty
        ? noteText
        : (_isDeposit ? '$accLabel জমা' : '$accLabel খরচ / উত্তোলন');

    final ok = await PartnerFinanceService.addAccountEntry(
      accountType: widget.accountType,
      accountId: _selectedAccountId,
      title: title,
      amount: amt,
      isDeposit: _isDeposit,
      note: noteText,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isDeposit
                ? '${PartnerFinanceService.formatTaka(amt)} $accLabel ব্যালেন্সে জমা হয়েছে'
                : '${PartnerFinanceService.formatTaka(amt)} $accLabel থেকে খরচ/উত্তোলন সংরক্ষিত হয়েছে',
          ),
          backgroundColor: _isDeposit ? PartnerTheme.primaryEmerald : PartnerTheme.primaryBlue,
        ),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(PartnerFinanceService.lastError ?? 'লেনদেন সংরক্ষণ করা যায়নি'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final accLabel = PartnerFinanceService.accountTypeLabel(widget.accountType);
    final matches = _matchingAccounts;
    final currentBal = PartnerFinanceService.balanceByType(widget.accountType);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '$accLabel — নতুন লেনদেন',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Current account balance badge
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Icon(
                    widget.accountType == 'cash'
                        ? Icons.account_balance_wallet_outlined
                        : (widget.accountType == 'bank'
                            ? Icons.account_balance_outlined
                            : Icons.phone_android_rounded),
                    size: 20,
                    color: PartnerTheme.primaryBlue,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'বর্তমান $accLabel ব্যালেন্স',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    PartnerFinanceService.formatTaka(currentBal),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: PartnerTheme.primaryBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Deposit vs Expense/Withdraw selector
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _isDeposit = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _isDeposit ? PartnerTheme.primaryEmerald : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isDeposit ? PartnerTheme.primaryEmerald : borderCol,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'জমা / আয় (+)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _isDeposit ? Colors.white : null,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _isDeposit = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: !_isDeposit ? PartnerTheme.dangerRose : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: !_isDeposit ? PartnerTheme.dangerRose : borderCol,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'খরচ / উত্তোলন (-)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: !_isDeposit ? Colors.white : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (matches.length > 1) ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _selectedAccountId,
                decoration: InputDecoration(
                  labelText: '$accLabel অ্যাকাউন্ট নির্বাচন করুন',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
                items: matches
                    .map((a) => DropdownMenuItem<String>(
                          value: a.id as String,
                          child: Text('${a.name}', overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _selectedAccountId = v),
              ),
            ],

            const SizedBox(height: 16),

            // 1. Amount FIRST (top)
            Text(
              'টাকার পরিমাণ (৳)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _isDeposit ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _amtCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                hintText: '০',
                prefixText: '৳ ',
                prefixStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 2. Note BELOW Amount
            const Text(
              'নোট / বিবরণ',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: _isDeposit
                    ? 'জমার বিবরণ বা নোট লিখুন (ঐচ্ছিক)...'
                    : 'খরচ বা উত্তোলনের বিবরণ লিখুন (ঐচ্ছিক)...',
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isDeposit ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 19),
                label: Text(
                  _saving ? 'সংরক্ষণ হচ্ছে...' : 'সংরক্ষণ করুন',
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dedicated full-page Total Report screen listing all transactions across
/// Cash, Bank, and Mobile Banking with Search, Voice Search, Account/Flow/Date Filter,
/// and PDF / Excel export.
class AccountTotalReportScreen extends StatefulWidget {
  const AccountTotalReportScreen({super.key});

  @override
  State<AccountTotalReportScreen> createState() => _AccountTotalReportScreenState();
}

class _AccountTotalReportScreenState extends State<AccountTotalReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _listening = false;
  String _searchQuery = '';
  String _accountFilter = 'all'; // 'all', 'cash', 'bank', 'mfs'
  String _flowFilter = 'all'; // 'all', 'in', 'out'
  String _datePreset = 'all'; // 'all', 'day', 'month', 'year', 'custom'
  DateTimeRange? _customRange;

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_listening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final available = await _speech.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) {
          setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!available) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ভয়েস সার্চ চালু করা যায়নি')),
      );
      return;
    }
    setState(() => _listening = true);
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.search,
        localeId: 'bn_BD',
      ),
      onResult: (res) {
        if (!mounted) return;
        setState(() {
          _searchCtrl.text = res.recognizedWords;
          _searchQuery = res.recognizedWords.trim();
        });
      },
    );
  }

  String _accountLabel(String t) {
    switch (t) {
      case 'cash':
        return 'ক্যাশ';
      case 'bank':
        return 'ব্যাংক';
      case 'mfs':
        return 'মোবাইল ব্যাংকিং';
      default:
        return 'সব অ্যাকাউন্ট';
    }
  }

  Color _accountColor(String t) {
    switch (t) {
      case 'cash':
        return PartnerTheme.primaryEmerald;
      case 'bank':
        return PartnerTheme.primaryBlue;
      case 'mfs':
        return const Color(0xFF0284C7);
      default:
        return PartnerTheme.primaryBlue;
    }
  }

  Future<void> _openFilterSheet() async {
    String tempAcc = _accountFilter;
    String tempFlow = _flowFilter;
    String tempDate = _datePreset;
    DateTimeRange? tempRange = _customRange;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'রিপোর্ট ফিল্টার করুন',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setSheet(() {
                        tempAcc = 'all';
                        tempFlow = 'all';
                        tempDate = 'all';
                        tempRange = null;
                      });
                    },
                    child: const Text('রিসেট'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('অ্যাকাউন্ট ধরন', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (id, label) in const [
                    ('all', 'সব অ্যাকাউন্ট'),
                    ('cash', 'ক্যাশ'),
                    ('bank', 'ব্যাংক'),
                    ('mfs', 'মোবাইল ব্যাংকিং'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: tempAcc == id,
                      selectedColor: PartnerTheme.primaryBlue.withValues(alpha: 0.18),
                      onSelected: (_) => setSheet(() => tempAcc = id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('লেনদেনের ধরন', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (id, label) in const [
                    ('all', 'সব'),
                    ('in', 'জমা (+)'),
                    ('out', 'খরচ / উত্তোলন (-)'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: tempFlow == id,
                      selectedColor: PartnerTheme.primaryBlue.withValues(alpha: 0.18),
                      onSelected: (_) => setSheet(() => tempFlow = id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('সময়কাল', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (id, label) in const [
                    ('all', 'সব সময়'),
                    ('day', 'আজ'),
                    ('month', 'এই মাস'),
                    ('year', 'এই বছর'),
                    ('custom', 'কাস্টম তারিখ'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: tempDate == id,
                      selectedColor: PartnerTheme.primaryBlue.withValues(alpha: 0.18),
                      onSelected: (_) async {
                        if (id == 'custom') {
                          final now = DateTime.now();
                          final picked = await showDateRangePicker(
                            context: ctx,
                            firstDate: DateTime(now.year - 2),
                            lastDate: now,
                            initialDateRange: tempRange ??
                                DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
                            helpText: 'তারিখ নির্বাচন করুন',
                            confirmText: 'নির্বাচন',
                            cancelText: 'বাতিল',
                          );
                          if (picked != null) {
                            setSheet(() {
                              tempRange = picked;
                              tempDate = 'custom';
                            });
                          }
                        } else {
                          setSheet(() => tempDate = id);
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PartnerTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    setState(() {
                      _accountFilter = tempAcc;
                      _flowFilter = tempFlow;
                      _datePreset = tempDate;
                      _customRange = tempRange;
                    });
                    Navigator.pop(ctx);
                  },
                  child: const Text('প্রয়োগ করুন', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<LedgerTransaction> _filteredTransactions() {
    final now = DateTime.now();
    DateTime? start;
    DateTime? end;
    if (_datePreset == 'day') {
      start = DateTime(now.year, now.month, now.day);
      end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    } else if (_datePreset == 'month') {
      start = DateTime(now.year, now.month, 1);
      final last = DateTime(now.year, now.month + 1, 0);
      end = DateTime(last.year, last.month, last.day, 23, 59, 59, 999);
    } else if (_datePreset == 'year') {
      start = DateTime(now.year, 1, 1);
      end = DateTime(now.year, 12, 31, 23, 59, 59, 999);
    } else if (_datePreset == 'custom' && _customRange != null) {
      start = DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day);
      end = DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day, 23, 59, 59, 999);
    }

    final q = _searchQuery.toLowerCase();
    final list = PartnerFinanceService.transactions.where((t) {
      if (t.accountType != 'cash' && t.accountType != 'bank' && t.accountType != 'mfs') {
        return false;
      }
      if (_accountFilter != 'all' && t.accountType != _accountFilter) return false;
      if (_flowFilter == 'in' && t.type != TransactionType.cashIn) return false;
      if (_flowFilter == 'out' && t.type == TransactionType.cashIn) return false;
      if (start != null && t.timestamp.isBefore(start)) return false;
      if (end != null && t.timestamp.isAfter(end)) return false;
      if (q.isNotEmpty) {
        final accBn = _accountLabel(t.accountType).toLowerCase();
        final hit = t.id.toLowerCase().contains(q) ||
            t.customerName.toLowerCase().contains(q) ||
            t.note.toLowerCase().contains(q) ||
            t.accountType.toLowerCase().contains(q) ||
            accBn.contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  Future<void> _export(List<LedgerTransaction> list, double totalIn, double totalOut, {required bool isExcel}) async {
    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title: 'মোট লেনদেনের রিপোর্ট (${_accountLabel(_accountFilter)})',
        subtitle: 'মোট এন্ট্রি: ${PartnerFinanceService.toBn(list.length)}টি',
        list: list,
        totalIn: totalIn,
        totalOut: totalOut,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('রিপোর্ট তৈরি করা যায়নি: $e'), backgroundColor: PartnerTheme.dangerRose),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final list = _filteredTransactions();
    final totalIn = list.where((t) => t.type == TransactionType.cashIn).fold(0.0, (s, t) => s + t.amount);
    final totalOut = list.where((t) => t.type != TransactionType.cashIn).fold(0.0, (s, t) => s + t.amount);
    final hasActiveFilter = _accountFilter != 'all' || _flowFilter != 'all' || _datePreset != 'all';

    return Scaffold(
      appBar: AppBar(
        title: const Text('মোট লেনদেনের রিপোর্ট', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
            tooltip: 'PDF ডাউনলোড',
            onPressed: () => _export(list, totalIn, totalOut, isExcel: false),
          ),
          IconButton(
            icon: const Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
            tooltip: 'Excel ডাউনলোড',
            onPressed: () => _export(list, totalIn, totalOut, isExcel: true),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Search + Voice + Filter row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: _listening ? 'শুনছি...' : 'লেনদেন, বিবরণ বা অ্যাকাউন্ট খুঁজুন...',
                      hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                      prefixIcon: const Icon(Icons.search_rounded, size: 19, color: PartnerTheme.primaryBlue),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 17),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      isDense: true,
                      filled: true,
                      fillColor: cardBg,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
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
                InkWell(
                  onTap: _toggleVoice,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _listening ? PartnerTheme.dangerRose : cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _listening ? PartnerTheme.dangerRose : borderCol,
                      ),
                    ),
                    child: Icon(
                      _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      size: 20,
                      color: _listening ? Colors.white : PartnerTheme.primaryBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _openFilterSheet,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: hasActiveFilter ? PartnerTheme.primaryBlue : cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: hasActiveFilter ? PartnerTheme.primaryBlue : borderCol,
                      ),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: hasActiveFilter ? Colors.white : PartnerTheme.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Active filter badge strip (if filtered) + list count
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Row(
              children: [
                Text(
                  '${_accountLabel(_accountFilter)} • মোট ${PartnerFinanceService.toBn(list.length)}টি লেনদেন',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: mutedCol),
                ),
                const Spacer(),
                if (hasActiveFilter)
                  InkWell(
                    onTap: () => setState(() {
                      _accountFilter = 'all';
                      _flowFilter = 'all';
                      _datePreset = 'all';
                      _customRange = null;
                    }),
                    child: const Text(
                      'ফিল্টার মুছুন',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: PartnerTheme.primaryBlue),
                    ),
                  ),
              ],
            ),
          ),

          // Dedicated Transaction List
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.receipt_long_outlined, size: 40, color: mutedCol),
                        const SizedBox(height: 8),
                        Text(
                          'কোনো লেনদেন পাওয়া যায়নি',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedCol),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final t = list[idx];
                      final isIn = t.type == TransactionType.cashIn;
                      final accColor = _accountColor(t.accountType);
                      return Container(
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
                                color: (isIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose)
                                    .withValues(alpha: 0.13),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                                size: 16,
                                color: isIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          t.customerName,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: accColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          _accountLabel(t.accountType),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: accColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (t.note.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      t.note,
                                      style: TextStyle(fontSize: 11, color: mutedCol),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 3),
                                  Text(
                                    PartnerFinanceService.formatBnDateTime(t.timestamp),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: PartnerTheme.primaryBlue,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${isIn ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isIn ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose,
                              ),
                            ),
                          ],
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
