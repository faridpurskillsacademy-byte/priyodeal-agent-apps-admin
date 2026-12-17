import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

class PurchaseExpenseHistoryScreen extends StatefulWidget {
  final int initialTab; // 0 = সব, 1 = শুধু ক্রয়, 2 = শুধু খরচ

  const PurchaseExpenseHistoryScreen({super.key, this.initialTab = 0});

  @override
  State<PurchaseExpenseHistoryScreen> createState() => _PurchaseExpenseHistoryScreenState();
}

class _PurchaseExpenseHistoryScreenState extends State<PurchaseExpenseHistoryScreen> {
  late int _tab;
  String _datePreset = 'all'; // all, today, yesterday, week, month

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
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

  bool _matchesDate(LedgerTransaction t, DateTime now) {
    final dt = t.timestamp;
    final todayStart = DateTime(now.year, now.month, now.day);
    if (_datePreset == 'today') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }
    if (_datePreset == 'yesterday') {
      final y = todayStart.subtract(const Duration(days: 1));
      return dt.year == y.year && dt.month == y.month && dt.day == y.day;
    }
    if (_datePreset == 'week') {
      return !dt.isBefore(todayStart.subtract(const Duration(days: 6)));
    }
    if (_datePreset == 'month') {
      return dt.year == now.year && dt.month == now.month;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final now = DateTime.now();

    // Merge: purchases (GET purchases) + cashbook expenses. Cashbook
    // purchase-payment rows are excluded here so a purchase is never
    // counted twice (once as purchase, once as expense).
    final purchaseTxs = _purchaseRows()
        .where((t) => _matchesDate(t, now))
        .toList();
    final expenseTxs = PartnerFinanceService.transactions
        .where(
          (t) =>
              t.type == TransactionType.dueOut &&
              PartnerFinanceService.countsAsFlow(t) &&
              !_isPurchase(t) &&
              !t.category.contains('সাপ্লায়ার'),
        )
        .where((t) => _matchesDate(t, now))
        .toList();
    final outTxs = [...purchaseTxs, ...expenseTxs]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    purchaseTxs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    expenseTxs.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final totalPurchase = purchaseTxs.fold(0.0, (s, t) => s + t.amount);
    final totalExpense = expenseTxs.fold(0.0, (s, t) => s + t.amount);

    final visible = _tab == 1 ? purchaseTxs : (_tab == 2 ? expenseTxs : outTxs);

    return Scaffold(
      appBar: AppBar(title: const Text('ক্রয় ও খরচের আলাদা হিস্ট্রি', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? PartnerTheme.primaryBlue.withValues(alpha: 0.14) : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isDark ? PartnerTheme.primaryBlue.withValues(alpha: 0.35) : const Color(0xFFBFDBFE)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('মোট পণ্য ক্রয় (${PartnerFinanceService.toBn(purchaseTxs.length)}টি)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: PartnerTheme.primaryBlue)),
                        const SizedBox(height: 4),
                        Text(PartnerFinanceService.formatTaka(totalPurchase), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? PartnerTheme.dangerRose.withValues(alpha: 0.14) : const Color(0xFFFEECEE),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isDark ? PartnerTheme.dangerRose.withValues(alpha: 0.35) : const Color(0xFFFFCDD2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('মোট দোকান খরচ (${PartnerFinanceService.toBn(expenseTxs.length)}টি)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: PartnerTheme.dangerRose)),
                        const SizedBox(height: 4),
                        Text(PartnerFinanceService.formatTaka(totalExpense), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Type Segment Bar (সব / শুধু ক্রয় / শুধু খরচ)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(child: _segBtn(0, 'সব (${PartnerFinanceService.toBn(outTxs.length)})')),
                const SizedBox(width: 6),
                Expanded(child: _segBtn(1, 'পণ্য ক্রয় (${PartnerFinanceService.toBn(purchaseTxs.length)})')),
                const SizedBox(width: 6),
                Expanded(child: _segBtn(2, 'দোকান খরচ (${PartnerFinanceService.toBn(expenseTxs.length)})')),
              ],
            ),
          ),

          // Date Preset Strip
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _datePill('all', 'সব তারিখ', cardBg, borderCol),
                _datePill('today', 'আজ', cardBg, borderCol),
                _datePill('yesterday', 'গতকাল', cardBg, borderCol),
                _datePill('week', 'গত ৭ দিন', cardBg, borderCol),
                _datePill('month', 'এই মাস', cardBg, borderCol),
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
                                        Expanded(child: Text(t.customerName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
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
                              Text('-${PartnerFinanceService.formatTaka(t.amount)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: accent)),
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
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: sel ? Colors.white : Colors.grey.shade700)),
      ),
    );
  }

  Widget _datePill(String id, String label, Color cardBg, Color borderCol) {
    final sel = _datePreset == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : null)),
        selected: sel,
        selectedColor: PartnerTheme.primaryBlue,
        backgroundColor: cardBg,
        shape: StadiumBorder(side: BorderSide(color: sel ? PartnerTheme.primaryBlue : borderCol)),
        onSelected: (_) => setState(() => _datePreset = id),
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
        title: const Text('খরচ মুছে ফেলবেন?', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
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
        title: const Text('খরচ এডিট করুন', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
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
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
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
                label: const Text('আপডেট করুন', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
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
                label: const Text('খরচ ডিলিট করুন', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: PartnerTheme.dangerRose)),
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
