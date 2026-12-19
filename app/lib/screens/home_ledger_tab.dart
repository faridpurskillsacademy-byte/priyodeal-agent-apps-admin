import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'account_history_screen.dart';
import 'barcode_report_screen.dart';

// ── Quick Action definition ──────────────────────────────────────────────────
class _QADef {
  final String key;
  final String label;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback Function(HomeLedgerTab w) onTapOf;

  const _QADef({
    required this.key,
    required this.label,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.onTapOf,
  });
}

// ── All 15 canonical quick actions (key order = canonical default) ────────────
/// Quick actions a personal account may see (personal accounting only).
const _personalQuickActionKeys = <String>{
  'members',
  'expense',
  'cash_book',
  'cash_close',
  'bank',
  'transfer',
  'report',
};

List<_QADef> _buildDefs(HomeLedgerTab w, {bool personal = false}) => [
      _QADef(
        key: 'pos',
        label: 'নতুন বিক্রয়\n(POS)',
        icon: Icons.point_of_sale_rounded,
        iconBg: const Color(0xFF10B981).withValues(alpha: 0.14),
        iconColor: const Color(0xFF059669),
        onTapOf: (w) => w.onGoToPos,
      ),
      _QADef(
        key: 'members',
        label: 'সদস্য লিস্ট',
        icon: Icons.groups_rounded,
        iconBg: const Color(0xFF0D9488).withValues(alpha: 0.14),
        iconColor: const Color(0xFF0D9488),
        onTapOf: (w) => w.onOpenLedger,
      ),
      _QADef(
        key: 'sale_return',
        label: 'বিক্রয় ফেরত',
        icon: Icons.assignment_return_outlined,
        iconBg: const Color(0xFFE11D48).withValues(alpha: 0.12),
        iconColor: const Color(0xFFE11D48),
        onTapOf: (w) => w.onOpenSaleReturn ?? w.onOpenLedger,
      ),
      _QADef(
        key: 'purchase',
        label: 'পণ্য ক্রয়',
        icon: Icons.add_shopping_cart_rounded,
        iconBg: const Color(0xFF4F46E5).withValues(alpha: 0.13),
        iconColor: const Color(0xFF4F46E5),
        onTapOf: (w) => w.onOpenPurchase ?? w.onOpenPurchaseOrExpense,
      ),
      _QADef(
        key: 'purchase_return',
        label: 'ক্রয় ফেরত',
        icon: Icons.keyboard_return_rounded,
        iconBg: const Color(0xFFEA580C).withValues(alpha: 0.14),
        iconColor: const Color(0xFFEA580C),
        onTapOf: (w) =>
            w.onOpenPurchaseReturn ?? w.onOpenSupplierDues ?? w.onOpenLedger,
      ),
      _QADef(
        key: 'expense',
        label: personal ? 'খরচ' : 'দোকান খরচ',
        icon: Icons.receipt_long_outlined,
        iconBg: const Color(0xFFE11D48).withValues(alpha: 0.12),
        iconColor: const Color(0xFFE11D48),
        onTapOf: (w) => w.onOpenExpense ?? w.onOpenPurchaseOrExpense,
      ),
      _QADef(
        key: 'cash_book',
        label: 'দৈনিক লেনদেন',
        icon: Icons.menu_book_rounded,
        iconBg: const Color(0xFFF59E0B).withValues(alpha: 0.15),
        iconColor: const Color(0xFFD97706),
        onTapOf: (w) => w.onOpenCashBook ?? w.onOpenCashBookOrClose,
      ),
      _QADef(
        key: 'cash_close',
        label: 'ক্যাশবক্স মিলাই',
        icon: Icons.calculate_rounded,
        iconBg: const Color(0xFF10B981).withValues(alpha: 0.15),
        iconColor: const Color(0xFF059669),
        onTapOf: (w) => w.onOpenCashClose ?? w.onOpenCashBookOrClose,
      ),
      _QADef(
        key: 'stock',
        label: 'পণ্য ও স্টক',
        icon: Icons.inventory_2_rounded,
        iconBg: const Color(0xFF0284C7).withValues(alpha: 0.14),
        iconColor: const Color(0xFF0284C7),
        onTapOf: (w) => w.onOpenStock,
      ),
      _QADef(
        key: 'voice',
        label: 'ভয়েস ও দ্রুত এন্ট্রি',
        icon: Icons.mic_none_rounded,
        iconBg: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
        iconColor: const Color(0xFF0284C7),
        onTapOf: (w) => w.onOpenVoiceEntry ?? w.onOpenVoiceOrNotes,
      ),
      _QADef(
        key: 'notes',
        label: 'ব্যবসার নোট',
        icon: Icons.checklist_rounded,
        iconBg: const Color(0xFF0D9488).withValues(alpha: 0.14),
        iconColor: const Color(0xFF0D9488),
        onTapOf: (w) => w.onOpenNotes ?? w.onOpenVoiceOrNotes,
      ),
      _QADef(
        key: 'bank',
        label: 'ব্যাংক ও MFS',
        icon: Icons.account_balance_rounded,
        iconBg: const Color(0xFF6366F1).withValues(alpha: 0.14),
        iconColor: const Color(0xFF4F46E5),
        onTapOf: (w) => w.onOpenAccounts,
      ),
      _QADef(
        key: 'transfer',
        label: 'ফান্ড ট্রান্সফার',
        icon: Icons.swap_horiz_rounded,
        iconBg: const Color(0xFF2563EB).withValues(alpha: 0.14),
        iconColor: const Color(0xFF2563EB),
        onTapOf: (w) => w.onOpenTransfer ?? w.onOpenAccounts,
      ),
      _QADef(
        key: 'report',
        label: 'লাভ-লোকসান ও ভ্যাট',
        icon: Icons.bar_chart_rounded,
        iconBg: const Color(0xFF0057FF).withValues(alpha: 0.12),
        iconColor: PartnerTheme.primaryBlue,
        onTapOf: (w) => w.onOpenMonthlyReport,
      ),
      _QADef(
        key: 'barcode_report',
        label: 'বারকোড রিপোর্ট',
        icon: Icons.qr_code_2_rounded,
        iconBg: const Color(0xFF0A3D7A).withValues(alpha: 0.12),
        iconColor: const Color(0xFF0A3D7A),
        onTapOf: (w) => () {},
      ),
    ];

// ── Widget ───────────────────────────────────────────────────────────────────
class HomeLedgerTab extends StatefulWidget {
  final VoidCallback onGoToPos;
  final VoidCallback onOpenAccounts;
  final void Function(String accountType) onOpenAccountHistory;
  final VoidCallback onOpenMonthlyReport;
  final VoidCallback? onOpenIncomeReport;
  final VoidCallback? onOpenExpenseReport;
  final VoidCallback? onOpenSalesReport;
  final VoidCallback onOpenStock;
  final VoidCallback onOpenLedger;
  final VoidCallback? onOpenSupplierDues;
  final VoidCallback onOpenPurchaseOrExpense;
  final VoidCallback? onOpenPurchase;
  final VoidCallback? onOpenExpense;
  final VoidCallback? onOpenSaleReturn;
  final VoidCallback? onOpenPurchaseReturn;
  final VoidCallback onOpenCashBookOrClose;
  final VoidCallback? onOpenCashBook;
  final VoidCallback? onOpenCashClose;
  final VoidCallback onOpenVoiceOrNotes;
  final VoidCallback? onOpenVoiceEntry;
  final VoidCallback? onOpenNotes;
  final VoidCallback? onOpenTransfer;

  const HomeLedgerTab({
    super.key,
    required this.onGoToPos,
    required this.onOpenAccounts,
    required this.onOpenAccountHistory,
    required this.onOpenMonthlyReport,
    this.onOpenIncomeReport,
    this.onOpenExpenseReport,
    this.onOpenSalesReport,
    required this.onOpenStock,
    required this.onOpenLedger,
    this.onOpenSupplierDues,
    required this.onOpenPurchaseOrExpense,
    this.onOpenPurchase,
    this.onOpenExpense,
    this.onOpenSaleReturn,
    this.onOpenPurchaseReturn,
    required this.onOpenCashBookOrClose,
    this.onOpenCashBook,
    this.onOpenCashClose,
    required this.onOpenVoiceOrNotes,
    this.onOpenVoiceEntry,
    this.onOpenNotes,
    this.onOpenTransfer,
  });

  @override
  State<HomeLedgerTab> createState() => _HomeLedgerTabState();
}

class _HomeLedgerTabState extends State<HomeLedgerTab> {
  bool _hideBalance = false;
  String _period = 'month'; // today, yesterday, week, month, all

  // Ordered list of action keys (session only; not persisted)
  List<String> _quickActionOrder = [];
  late List<_QADef> _allDefs;

  @override
  void initState() {
    super.initState();
    final personal = AuthService.isPersonalAccount;
    _allDefs = _buildDefs(widget, personal: personal)
        .where((d) => !personal || _personalQuickActionKeys.contains(d.key))
        .toList();
    _quickActionOrder = _allDefs.map((d) => d.key).toList();
  }

  Future<void> _saveOrder(List<String> order) async {}

  _QADef? _defForKey(String key) {
    try {
      return _allDefs.firstWhere((d) => d.key == key);
    } catch (_) {
      return null;
    }
  }

  String _mask(double amt) =>
      _hideBalance ? '৳ •••••' : PartnerFinanceService.formatTaka(amt);

  // ── Reorder bottom sheet ───────────────────────────────────────────────────
  void _showReorderSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ReorderSheet(
        allDefs: _allDefs,
        initialOrder: List<String>.from(_quickActionOrder),
        onSave: (newOrder) {
          setState(() => _quickActionOrder = newOrder);
          _saveOrder(newOrder);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final totalBalance = PartnerFinanceService.totalBalance;
    final cashBal = PartnerFinanceService.cashBalance;
    final bankBal = PartnerFinanceService.bankBalance;
    final mfsBal = PartnerFinanceService.mfsBalance;
    final monthlyIncome = PartnerFinanceService.incomeForPeriod(_period);
    final monthlySales = PartnerFinanceService.salesForPeriod(_period);
    final monthlyExpense = PartnerFinanceService.expenseForPeriod(_period);
    final totalReceivable = PartnerFinanceService.totalCustomerDues;
    final totalPayable = PartnerFinanceService.totalSupplierPayables;
    final totalInvoicesCount = PartnerFinanceService.invoiceCountForPeriod(_period);
    final txs = PartnerFinanceService.transactions;

    // Build ordered tile list
    final orderedDefs = _quickActionOrder
        .map(_defForKey)
        .where((d) => d != null)
        .cast<_QADef>()
        .toList();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Balance Card ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111C33) : const Color(0xFF0C2340),
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x280C2340),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'মোট ব্যালেন্স',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () =>
                              setState(() => _hideBalance = !_hideBalance),
                          child: Icon(
                            _hideBalance
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AccountHistoryScreen(accountType: 'all'),
                            ),
                          ),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.assessment_outlined, size: 13, color: Colors.white),
                                SizedBox(width: 4),
                                Text(
                                  'রিপোর্ট',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: widget.onOpenAccounts,
                      child: Row(
                        children: [
                          Text(
                            _mask(totalBalance),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right_rounded,
                              color: Colors.white70, size: 20),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                        child: _accountPill('cash',
                            Icons.account_balance_wallet_outlined, 'ক্যাশ',
                            _mask(cashBal))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _accountPill('bank',
                            Icons.account_balance_outlined, 'ব্যাংক',
                            _mask(bankBal))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _accountPill('mfs', Icons.phone_android_rounded,
                            'মোবাইল ব্যাংকিং', _mask(mfsBal))),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── Period filter (আজ/গতকাল/৭ দিন/এই মাস/সব) ─────────────────────
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (key, label) in const [
                  ('today', 'আজ'),
                  ('yesterday', 'গতকাল'),
                  ('week', '৭ দিন'),
                  ('month', 'এই মাস'),
                  ('all', 'সব'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(label,
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _period == key ? Colors.white : null)),
                      selected: _period == key,
                      selectedColor: PartnerTheme.primaryBlue,
                      onSelected: (_) => setState(() => _period = key),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // ── Monthly summary cards (আয় & ব্যয়) ───────────────────────────
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenIncomeReport ?? widget.onOpenMonthlyReport,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? PartnerTheme.primaryEmerald.withValues(alpha: 0.14)
                          : const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? PartnerTheme.primaryEmerald.withValues(alpha: 0.35)
                            : const Color(0xFFC8E6C9),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                  color: Color(0xFF2E7D32),
                                  shape: BoxShape.circle),
                              child:
                                  const Icon(Icons.add, size: 12, color: Colors.white),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'আয়',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFF2E7D32)),
                            ),
                            const Spacer(),
                            Text('নগদ আয় ›',
                                style: TextStyle(fontSize: 10, color: mutedCol)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _mask(monthlyIncome),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF1B5E20)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap:
                      widget.onOpenExpenseReport ?? widget.onOpenMonthlyReport,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? PartnerTheme.dangerRose.withValues(alpha: 0.14)
                          : const Color(0xFFFEECEE),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? PartnerTheme.dangerRose.withValues(alpha: 0.35)
                            : const Color(0xFFFFCDD2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                  color: Color(0xFFD32F2F),
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.remove,
                                  size: 12, color: Colors.white),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'ব্যয়',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFFFDA4AF)
                                      : const Color(0xFFD32F2F)),
                            ),
                            const Spacer(),
                            Text(AuthService.isPersonalAccount ? 'খরচ ›' : 'খরচ/ক্রয় ›',
                                style: TextStyle(fontSize: 10, color: mutedCol)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _mask(monthlyExpense),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFFB71C1C)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── মোট বিক্রি & দেনা-পাওনা ─────────────────────────────────────
          Row(
            children: [
              if (!AuthService.isPersonalAccount) ...[
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenSalesReport ?? widget.onOpenMonthlyReport,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? PartnerTheme.primaryBlue.withValues(alpha: 0.14)
                          : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? PartnerTheme.primaryBlue.withValues(alpha: 0.35)
                            : const Color(0xFFBFDBFE),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3.5),
                              decoration: const BoxDecoration(
                                  color: PartnerTheme.primaryBlue,
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.shopping_bag_outlined,
                                  size: 11, color: Colors.white),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'মোট বিক্রি',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : const Color(0xFF1D4ED8)),
                            ),
                            const Spacer(),
                            Text(
                                '${PartnerFinanceService.toBn(totalInvoicesCount)}টি বিল ›',
                                style: TextStyle(fontSize: 10, color: mutedCol)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _mask(monthlySales),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF052668)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ],
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenLedger,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFFF59E0B).withValues(alpha: 0.13)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
                            : const Color(0xFFFDE68A),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3.5),
                              decoration: const BoxDecoration(
                                  color: Color(0xFFD97706),
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.swap_horiz_rounded,
                                  size: 11, color: Colors.white),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'দেনা-পাওনা',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFFFCD34D)
                                      : const Color(0xFFB45309)),
                            ),
                            const Spacer(),
                            Icon(Icons.chevron_right_rounded,
                                size: 15, color: mutedCol),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('পাওনা',
                                      style: TextStyle(
                                          fontSize: 9.5,
                                          color: mutedCol,
                                          fontWeight: FontWeight.w600)),
                                  Text(
                                    _mask(totalReceivable),
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: isDark
                                            ? const Color(0xFF6EE7B7)
                                            : const Color(0xFF047857)),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                                width: 1,
                                height: 22,
                                color: isDark
                                    ? Colors.white12
                                    : const Color(0xFFFDE68A)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('দেনা',
                                      style: TextStyle(
                                          fontSize: 9.5,
                                          color: mutedCol,
                                          fontWeight: FontWeight.w600)),
                                  Text(
                                    _mask(totalPayable),
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: isDark
                                            ? const Color(0xFFFDA4AF)
                                            : const Color(0xFFBE123C)),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── কুইক একশনস section header ─────────────────────────────────────
          Row(
            children: [
              const Text(
                'কুইক একশনস',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Tooltip(
                message: 'কুইক অ্যাকশন সাজান',
                child: InkWell(
                  onTap: _showReorderSheet,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.swap_vert_rounded,
                      size: 22,
                      color: mutedCol,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Flat 3-col grid of all quick actions ──────────────────────────
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.98,
            children: orderedDefs
                .map((def) => _quickActionCard(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      iconBg: def.iconBg,
                      iconColor: def.iconColor,
                      icon: def.icon,
                      label: def.label,
                      onTap: def.key == 'barcode_report'
                          ? () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const BarcodeReportScreen(),
                                ),
                              )
                          : def.onTapOf(widget),
                    ))
                .toList(),
          ),
          const SizedBox(height: 18),

          // ── সাম্প্রতিক লেনদেন ─────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('সাম্প্রতিক লেনদেন',
                  style:
                      TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
              InkWell(
                onTap: widget.onOpenCashBook ?? widget.onOpenCashBookOrClose,
                child: const Text('আরও দেখুন ›',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: PartnerTheme.primaryBlue)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: txs.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 36,
                              color: mutedCol.withValues(alpha: 0.5)),
                          const SizedBox(height: 6),
                          Text('এখনো কোনো লেনদেন যোগ করা হয়নি',
                              style: TextStyle(fontSize: 12, color: mutedCol)),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: txs.take(4).map((t) {
                      final isIncome = t.type == TransactionType.cashIn;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: (isIncome
                                        ? PartnerTheme.primaryEmerald
                                        : PartnerTheme.dangerRose)
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isIncome
                                    ? Icons.south_west_rounded
                                    : Icons.north_east_rounded,
                                size: 15,
                                color: isIncome
                                    ? PartnerTheme.primaryEmerald
                                    : PartnerTheme.dangerRose,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.customerName,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700),
                                      overflow: TextOverflow.ellipsis),
                                  Text(t.note,
                                      style: TextStyle(
                                          fontSize: 10.5, color: mutedCol),
                                      overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            Text(
                              '${isIncome ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isIncome
                                    ? PartnerTheme.primaryEmerald
                                    : PartnerTheme.dangerRose,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _accountPill(
      String accountType, IconData icon, String title, String amount) {
    return InkWell(
      onTap: () => widget.onOpenAccountHistory(accountType),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 13, color: Colors.white70),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 10, color: Colors.white70),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    size: 12, color: Colors.white54),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              amount,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickActionCard({
    required Color cardBg,
    required Color borderCol,
    required Color iconBg,
    required Color iconColor,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, height: 1.18),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Reorder bottom sheet (stateful widget) ────────────────────────────────────
class _ReorderSheet extends StatefulWidget {
  final List<_QADef> allDefs;
  final List<String> initialOrder;
  final void Function(List<String> newOrder) onSave;

  const _ReorderSheet({
    required this.allDefs,
    required this.initialOrder,
    required this.onSave,
  });

  @override
  State<_ReorderSheet> createState() => _ReorderSheetState();
}

class _ReorderSheetState extends State<_ReorderSheet> {
  late List<String> _order;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _order = List<String>.from(widget.initialOrder);
  }

  List<_QADef> get _filtered {
    final q = _search.toLowerCase().trim();
    return widget.allDefs
        .where((d) => _order.contains(d.key))
        .where((d) =>
            q.isEmpty || d.label.toLowerCase().replaceAll('\n', ' ').contains(q))
        .toList()
      ..sort((a, b) => _order.indexOf(a.key) - _order.indexOf(b.key));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF111C33) : Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final filtered = _filtered;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: borderCol,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryIndigo,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.swap_vert_rounded,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'কুইক অ্যাকশন সাজান',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'সাজাতে যেকোনো সারি চেপে ধরে টেনে নিন',
                        style: TextStyle(fontSize: 11, color: mutedCol),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          // Search bar
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'খুঁজুন...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderCol),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderCol),
                ),
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF1A2640)
                    : const Color(0xFFF8FAFC),
              ),
            ),
          ),
          const SizedBox(height: 4),
          // Reorderable list
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.52,
            ),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              itemCount: filtered.length,
              onReorderItem: (oldIdx, newIdx) {
                if (!mounted) return;
                setState(() {
                  if (_search.trim().isEmpty) {
                    final key = _order.removeAt(oldIdx);
                    _order.insert(newIdx, key);
                  } else {
                    final movedKey = filtered[oldIdx].key;
                    final targetKey = filtered[newIdx].key;
                    final fromFull = _order.indexOf(movedKey);
                    final toFull = _order.indexOf(targetKey);
                    if (fromFull >= 0 && toFull >= 0) {
                      _order.removeAt(fromFull);
                      _order.insert(toFull, movedKey);
                    }
                  }
                });
              },
              itemBuilder: (ctx, idx) {
                final def = filtered[idx];
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(def.key),
                  index: idx,
                  child: Container(
                    margin: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1A2640)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 12),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                              color: def.iconBg, shape: BoxShape.circle),
                          child: Icon(def.icon,
                              size: 18, color: def.iconColor),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            def.label.replaceAll('\n', ' '),
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                        ReorderableDragStartListener(
                          index: idx,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            child: Icon(Icons.drag_indicator_rounded,
                                size: 22, color: mutedCol),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          // Save button
          Padding(
            padding:
                const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  widget.onSave(List<String>.from(_order));
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text(
                  'সংরক্ষণ করুন',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryIndigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
