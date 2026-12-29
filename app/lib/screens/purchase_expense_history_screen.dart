import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';

class PurchaseExpenseHistoryScreen extends StatefulWidget {
  final int initialTab; // 0 = সব, 1 = শুধু ক্রয়, 2 = শুধু খরচ

  const PurchaseExpenseHistoryScreen({super.key, this.initialTab = 0});

  @override
  State<PurchaseExpenseHistoryScreen> createState() => _PurchaseExpenseHistoryScreenState();
}

class _PurchaseExpenseHistoryScreenState extends State<PurchaseExpenseHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  late int _tab;
  String _searchQuery = '';
  String _categoryFilter = 'সব ক্যাটাগরি';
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

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _bn2(int n) => PartnerFinanceService.toBn(n).padLeft(2, '০');

  String _fmtBnDayMonthYear(DateTime d) =>
      '${_bn2(d.day)} ${_bnMonths[d.month - 1]}, ${PartnerFinanceService.toBn(d.year % 100)}';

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

  Future<void> _exportReport(
    List<LedgerTransaction> list,
    double totalOut, {
    required bool isExcel,
  }) async {
    final title = _tab == 1
        ? 'পণ্য ক্রয় হিস্ট্রি'
        : (_tab == 2 ? 'দোকান খরচ হিস্ট্রি' : 'ক্রয় ও খরচ হিস্ট্রি');
    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title: '$title (${PartnerFinanceService.activeOutletName})',
        subtitle: '$_rangeHeaderText • ক্যাটাগরি: $_categoryFilter • মোট: ${list.length}টি',
        list: list,
        totalIn: 0,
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

  bool _isPurchase(LedgerTransaction t) {
    return t.id.startsWith('PO-') ||
        t.category.contains('ক্রয়') ||
        t.category.toLowerCase().contains('purchase');
  }

  /// Purchase rows come from GET purchases (real totals/dates), not
  /// from guessing cashbook titles.
  List<LedgerTransaction> _purchaseRows() {
    return PartnerFinanceService.purchases.map((m) {
      final total = apiNum(m, ['total', 'total_amount', 'amount']);
      final paid = apiNum(m, ['paid', 'paid_amount']);
      final due = m.containsKey('due') || m.containsKey('due_amount')
          ? apiNum(m, ['due', 'due_amount'])
          : (total - paid).clamp(0.0, double.infinity);
      final supplier = apiStr(m, ['supplier_name', 'supplier'], 'সাপ্লায়ার');
      return LedgerTransaction(
        id: 'PO-${apiStr(m, ['id'])}',
        customerName: 'ক্রয় — $supplier',
        amount: total,
        type: TransactionType.dueOut,
        note:
            'পরিশোধ ${PartnerFinanceService.formatTaka(paid)}'
            '${due > 0 ? ' • বাকি ${PartnerFinanceService.formatTaka(due)}' : ''}',
        accountType: apiStr(m, ['account_type', 'payment_method'], 'cash'),
        timestamp: apiDate(m, ['date', 'created_at']),
        category: 'পণ্য ক্রয়',
      );
    }).toList();
  }

  bool _matchesDate(LedgerTransaction t) {
    final dt = t.timestamp;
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

  bool _matchesSearchAndCategory(LedgerTransaction t) {
    if (_categoryFilter != 'সব ক্যাটাগরি' &&
        t.category != _categoryFilter &&
        !t.customerName.contains(_categoryFilter)) {
      return false;
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return t.customerName.toLowerCase().contains(q) ||
        t.category.toLowerCase().contains(q) ||
        t.note.toLowerCase().contains(q) ||
        t.id.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final rawPurchases = _purchaseRows().where(_matchesDate).toList();
    final rawExpenses = PartnerFinanceService.transactions
        .where(
          (t) =>
              t.type == TransactionType.dueOut &&
              PartnerFinanceService.countsAsFlow(t) &&
              !_isPurchase(t) &&
              !t.category.contains('সাপ্লায়ার'),
        )
        .where(_matchesDate)
        .toList();

    final availableCategories = <String>{
      'সব ক্যাটাগরি',
      ...rawPurchases.map((e) => e.category).where((e) => e.isNotEmpty),
      ...rawExpenses.map((e) => e.category).where((e) => e.isNotEmpty),
    }.toList();

    final purchaseTxs = rawPurchases.where(_matchesSearchAndCategory).toList();
    final expenseTxs = rawExpenses.where(_matchesSearchAndCategory).toList();
    final outTxs = [...purchaseTxs, ...expenseTxs]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    purchaseTxs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    expenseTxs.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final totalPurchase = purchaseTxs.fold(0.0, (s, t) => s + t.amount);
    final totalExpense = expenseTxs.fold(0.0, (s, t) => s + t.amount);

    final visible = _tab == 1 ? purchaseTxs : (_tab == 2 ? expenseTxs : outTxs);
    final visibleTotal = visible.fold(0.0, (s, t) => s + t.amount);
    final canStep = _mode == 'day' || _mode == 'month' || _mode == 'year';
    final heroLabel = _tab == 1
        ? 'মোট পণ্য ক্রয়'
        : (_tab == 2 ? 'মোট দোকান খরচ' : 'মোট ক্রয় ও খরচ');

    return Scaffold(
      appBar: AppBar(
        title: const Text('ক্রয় ও খরচের আলাদা হিস্ট্রি', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          PopupMenuButton<bool>(
            tooltip: 'রিপোর্ট ডাউনলোড',
            icon: const Icon(Icons.download_rounded),
            onSelected: (isExcel) =>
                _exportReport(visible, visibleTotal, isExcel: isExcel),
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
          // 1. Blue Date-Stepper Hero Card (same model as Sales Ledger)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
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
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          heroLabel,
                          style: const TextStyle(
                            color: Color(0xFFFDE68A),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          PartnerFinanceService.formatTaka(visibleTotal),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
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

          // 2. 5-Tab Date Model: দিন | মাস | বছর | সব সময় | কাস্টম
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
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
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
                                  fontSize: 11,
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
                  if (key != 'custom') const SizedBox(width: 5),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 3. Search Bar + Category Filter Icon on ONE Line
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'খরচ, সাপ্লায়ার বা নোট খুঁজুন...',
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
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: 'ক্যাটাগরি ফিল্টার',
                  initialValue: _categoryFilter,
                  onSelected: (v) => setState(() => _categoryFilter = v),
                  itemBuilder: (_) => availableCategories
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
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 4. Type Segment Bar (সব / শুধু ক্রয় / শুধু খরচ)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(child: _segBtn(0, 'সব (${PartnerFinanceService.toBn(outTxs.length)})')),
                const SizedBox(width: 6),
                Expanded(child: _segBtn(1, 'ক্রয় (${PartnerFinanceService.formatTaka(totalPurchase)})')),
                const SizedBox(width: 6),
                Expanded(child: _segBtn(2, 'খরচ (${PartnerFinanceService.formatTaka(totalExpense)})')),
              ],
            ),
          ),
          const SizedBox(height: 6),

          Expanded(
            child: visible.isEmpty
                ? const Center(child: Text('এই ফিল্টারে কোনো ক্রয় বা খরচের তথ্য নেই', style: TextStyle(color: Colors.grey)))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final t = visible[i];
                      final isPur = _isPurchase(t);
                      final accent = isPur ? PartnerTheme.primaryBlue : PartnerTheme.dangerRose;
                      return InkWell(
                        onTap: isPur
                            ? null
                            : () async {
                                final changed = await Navigator.of(context).push<bool>(
                                  MaterialPageRoute(
                                    builder: (_) => EditExpenseScreen(transaction: t),
                                  ),
                                );
                                if (changed == true && mounted) setState(() {});
                              },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderCol),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: accent.withValues(alpha: 0.14),
                                child: Icon(isPur ? Icons.shopping_bag_outlined : Icons.money_off_csred_outlined, size: 17, color: accent),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(t.customerName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                                          child: Text(
                                            isPur ? 'ক্রয়' : (t.type == TransactionType.drawings ? 'উত্তোলন' : 'খরচ'),
                                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: accent),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${t.note} • মাধ্যম: ${PartnerFinanceService.accountTypeLabel(t.accountType)}',
                                      style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Text(
                                          PartnerFinanceService.formatBnDateTime(t.timestamp),
                                          style: const TextStyle(fontSize: 10, color: PartnerTheme.primaryBlue, fontWeight: FontWeight.w600),
                                        ),
                                        if (!isPur) ...[
                                          const SizedBox(width: 8),
                                          const Icon(Icons.edit_outlined, size: 12, color: Colors.grey),
                                          const SizedBox(width: 2),
                                          const Text('এডিট', style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.w700)),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('-${PartnerFinanceService.formatTaka(t.amount)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: accent)),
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

  Widget _segBtn(int index, String label) {
    final sel = _tab == index;
    return InkWell(
      onTap: () => setState(() => _tab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: sel ? PartnerTheme.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: sel ? PartnerTheme.primaryBlue : const Color(0xFFCBD5E1)),
        ),
        alignment: Alignment.center,
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sel ? Colors.white : Colors.grey.shade700)),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-Screen Edit / Delete Expense Page
// ─────────────────────────────────────────────────────────────────────────────
class EditExpenseScreen extends StatefulWidget {
  final LedgerTransaction transaction;

  const EditExpenseScreen({super.key, required this.transaction});

  @override
  State<EditExpenseScreen> createState() => _EditExpenseScreenState();
}

class _EditExpenseScreenState extends State<EditExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amtCtrl;
  late final TextEditingController _noteCtrl;
  late String _accountType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.transaction.customerName);
    _amtCtrl = TextEditingController(text: widget.transaction.amount.toStringAsFixed(0));
    _noteCtrl = TextEditingController(text: widget.transaction.note);
    _accountType = widget.transaction.accountType;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final newAmt = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (newAmt <= 0) return;

    setState(() => _saving = true);
    await PartnerFinanceService.updateExpenseTransaction(
      txId: widget.transaction.id,
      title: _titleCtrl.text.trim(),
      newAmount: newAmt,
      newAccountType: _accountType,
      note: _noteCtrl.text.trim().isEmpty ? widget.transaction.note : _noteCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _saving = false);
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('খরচ মুছে ফেলবেন?', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
        content: Text(
          '${widget.transaction.customerName} (${PartnerFinanceService.formatTaka(widget.transaction.amount)}) মুছে ফেললে অ্যাকাউন্টে টাকা ফেরত যুক্ত হবে।',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: PartnerTheme.dangerRose, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('মুছে ফেলুন'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await PartnerFinanceService.deleteExpenseTransaction(widget.transaction.id);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final surfaceBg = isDark ? const Color(0xFF0D1526) : const Color(0xFFF5F7FB);

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        title: const Text('খরচ এডিট করুন', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: PartnerTheme.dangerRose),
            tooltip: 'খরচ মুছুন',
            onPressed: _confirmDelete,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Amount Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderCol),
                ),
                child: TextFormField(
                  controller: _amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                    labelText: 'পরিমাণ (৳) *',
                    prefixText: '৳ ',
                    border: InputBorder.none,
                  ),
                  validator: (v) {
                    final d = double.tryParse(v?.trim() ?? '');
                    return (d == null || d <= 0) ? 'সঠিক পরিমাণ দিন' : null;
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Title & Account & Note Card
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'খরচের খাত / শিরোনাম *',
                        prefixIcon: Icon(Icons.category_outlined, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'শিরোনাম দিন' : null,
                    ),
                    Divider(height: 1, color: borderCol),
                    DropdownButtonFormField<String>(
                      initialValue: _accountType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'প্রদানকারী মাধ্যম',
                        prefixIcon: Icon(Icons.account_balance_wallet_outlined, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'cash', child: Text('ক্যাশ')),
                        DropdownMenuItem(value: 'bank', child: Text('ব্যাংক')),
                        DropdownMenuItem(value: 'mfs', child: Text('মোবাইল ব্যাংকিং')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _accountType = v);
                      },
                    ),
                    Divider(height: 1, color: borderCol),
                    TextFormField(
                      controller: _noteCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'নোট (ঐচ্ছিক)',
                        prefixIcon: Icon(Icons.notes_rounded, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded, size: 20),
                label: const Text('আপডেট করুন', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF28559A),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _saving ? null : _confirmDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 19, color: PartnerTheme.dangerRose),
                label: const Text('খরচ ডিলিট করুন', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: PartnerTheme.dangerRose)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: PartnerTheme.dangerRose),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
