import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';
import 'barcode_report_screen.dart';
import 'business_referral_dashboard_screen.dart';
import 'personal_budget_screen.dart';
import 'personal_services_screens.dart';
import 'sms_dashboard_screen.dart';
import 'staff_report_screen.dart';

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
      _QADef(
        key: 'staff_report',
        label: 'স্টাফ রিপোর্ট',
        icon: Icons.badge_outlined,
        iconBg: const Color(0xFF7C3AED).withValues(alpha: 0.14),
        iconColor: const Color(0xFF7C3AED),
        onTapOf: (w) => () {},
      ),
      _QADef(
        key: 'online_shop',
        label: 'অনলাইন শপ\nম্যানেজমেন্ট',
        icon: Icons.storefront_rounded,
        iconBg: PartnerTheme.primaryBlue.withValues(alpha: 0.13),
        iconColor: PartnerTheme.primaryBlue,
        onTapOf: (w) => w.onOpenOnlineShop ?? () {},
      ),
      if (!personal)
        _QADef(
          key: 'referral_dashboard',
          label: 'রেফারেল\nআয়',
          icon: Icons.stars_rounded,
          iconBg: const Color(0xFFD97706).withValues(alpha: 0.14),
          iconColor: const Color(0xFFD97706),
          onTapOf: (w) => () {},
        ),
      if (!personal)
        _QADef(
          key: 'sms_dashboard',
          label: 'এসএমএস',
          icon: Icons.sms_outlined,
          iconBg: const Color(0xFF0284C7).withValues(alpha: 0.14),
          iconColor: const Color(0xFF0284C7),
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
  final VoidCallback? onOpenOnlineShop;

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
    this.onOpenOnlineShop,
  });

  @override
  State<HomeLedgerTab> createState() => _HomeLedgerTabState();
}

class _HomeLedgerTabState extends State<HomeLedgerTab> {
  bool _hideBalance = false;
  String _periodMode = 'month'; // day, month, year, all, custom
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  List<BudgetCategoryItem> _personalBudgets = [];
  final TextEditingController _personalSearchCtrl = TextEditingController();
  final stt.SpeechToText _personalSpeech = stt.SpeechToText();
  bool _personalListening = false;
  String _personalSearchQuery = '';

  @override
  void dispose() {
    _personalSearchCtrl.dispose();
    if (_personalListening) _personalSpeech.stop();
    super.dispose();
  }

  Future<void> _togglePersonalVoiceSearch() async {
    if (_personalListening) {
      await _personalSpeech.stop();
      if (mounted) setState(() => _personalListening = false);
      return;
    }
    try {
      final ok = await _personalSpeech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => _personalListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _personalListening = false);
        },
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ভয়েস সার্চ চালু করা যায়নি — মাইক্রোফোন অনুমতি যাচাই করুন'),
          ),
        );
        return;
      }
      setState(() => _personalListening = true);
      await _personalSpeech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _personalSearchQuery = res.recognizedWords;
            _personalSearchCtrl.text = res.recognizedWords;
            _personalSearchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _personalSearchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _personalListening = false);
    }
  }

  Future<void> _loadPersonalBudgets() async {
    final list = await PersonalBudgetStore.load();
    if (mounted) setState(() => _personalBudgets = list);
  }

  DateTimeRange? get _effectiveRange {
    switch (_periodMode) {
      case 'day':
        final d = DateTime(_anchor.year, _anchor.month, _anchor.day);
        return DateTimeRange(start: d, end: d);
      case 'month':
        return DateTimeRange(
          start: DateTime(_anchor.year, _anchor.month, 1),
          end: DateTime(_anchor.year, _anchor.month + 1, 0),
        );
      case 'year':
        return DateTimeRange(
          start: DateTime(_anchor.year, 1, 1),
          end: DateTime(_anchor.year, 12, 31),
        );
      case 'custom':
        return _customRange;
      default:
        return null;
    }
  }

  String get _effectivePeriodKey => _periodMode == 'all' ? 'all' : 'custom';

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      initialDateRange: _customRange ??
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
    if (personal) {
      _loadPersonalBudgets();
    }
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

  Widget _buildPersonalHome({
    required BuildContext context,
    required bool isDark,
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
    required double totalBalance,
    required double monthlyIncome,
    required double monthlyExpense,
    required double totalReceivable,
    required double totalPayable,
  }) {
    final budgetSummary = PersonalBudgetStore.summarize(_personalBudgets);
    final budgetRemaining = budgetSummary.totalLimit - budgetSummary.totalSpent;
    final budgetPct = budgetSummary.pct.clamp(0.0, 100.0);
    final netSavings = PersonalBudgetStore.savingsTotalCache;

    Future<void> openBudget() async {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PersonalBudgetScreen()),
      );
      await _loadPersonalBudgets();
    }

    return Column(
      children: [
        // 1. Pinned Top Interactive Search Bar (typing + voice + live results)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: TextField(
            controller: _personalSearchCtrl,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _personalSearchQuery = v),
            onSubmitted: (v) {
              final q = v.trim();
              if (q.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PersonalShoppingScreen(initialQuery: q),
                ),
              );
            },
            decoration: InputDecoration(
              hintText: 'দোকান, পণ্য, ডাক্তার বা সেবা খুঁজুন...',
              hintStyle: TextStyle(fontSize: 13.5, color: mutedCol),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 20,
                color: PartnerTheme.primaryBlue,
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_personalSearchQuery.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _personalSearchCtrl.clear();
                        setState(() => _personalSearchQuery = '');
                      },
                    ),
                  IconButton(
                    tooltip: 'ভয়েস সার্চ',
                    icon: Icon(
                      _personalListening
                          ? Icons.mic_rounded
                          : Icons.mic_none_rounded,
                      size: 20,
                      color: _personalListening
                          ? PartnerTheme.dangerRose
                          : PartnerTheme.primaryBlue,
                    ),
                    onPressed: _togglePersonalVoiceSearch,
                  ),
                ],
              ),
              isDense: true,
              filled: true,
              fillColor: isDark
                  ? const Color(0xFF1E293B)
                  : const Color(0xFFF1F5F9),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(color: borderCol),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(color: borderCol),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(
                  color: PartnerTheme.primaryBlue,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ),
        if (_personalSearchQuery.trim().isNotEmpty)
          Expanded(
            child: _buildPersonalLiveSearchResults(
              context: context,
              query: _personalSearchQuery.trim(),
              cardBg: cardBg,
              borderCol: borderCol,
              mutedCol: mutedCol,
              onOpenBudget: openBudget,
            ),
          )
        else
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
          // 1b. Admin-Managed Promotional Banner Slider (right below search bar)
          _PersonalBannerSlider(
            onTapShopping: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PersonalShoppingScreen()),
            ),
            onTapDoctor: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PersonalDoctorBookingScreen(),
              ),
            ),
            onTapWallet: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PersonalWalletReportScreen(),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 1c. Period Tabs (দিন | মাস | বছর | কাস্টম) above মোট ব্যালেন্স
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
                          _periodMode = key;
                          _anchor = DateTime.now();
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _periodMode == key
                            ? PartnerTheme.primaryBlue
                            : cardBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _periodMode == key
                              ? PartnerTheme.primaryBlue
                              : borderCol,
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
                              color: _periodMode == key
                                  ? Colors.white
                                  : PartnerTheme.brandOrange,
                            ),
                            const SizedBox(width: 2),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color:
                                    _periodMode == key ? Colors.white : null,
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
          const SizedBox(height: 10),

          // 2. MyGP-style Elevated Balance Card (মোট ব্যালেন্স + পাওনা/দেনা)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        '৳',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: widget.onOpenAccounts,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'অবশিষ্ট ব্যালেন্স',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: mutedCol,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () => setState(
                                    () => _hideBalance = !_hideBalance,
                                  ),
                                  child: Icon(
                                    _hideBalance
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 16,
                                    color: mutedCol,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _hideBalance
                                  ? '৳ •••••'
                                  : (monthlyIncome - monthlyExpense < 0
                                      ? '-${PartnerFinanceService.formatTaka((monthlyIncome - monthlyExpense).abs())}'
                                      : PartnerFinanceService.formatTaka(
                                          monthlyIncome - monthlyExpense,
                                        )),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: (monthlyIncome - monthlyExpense) < 0
                                    ? PartnerTheme.dangerRose
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: widget.onOpenExpense ?? widget.onOpenAccounts,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PartnerTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'খরচ যোগ করুন',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                Divider(height: 22, color: borderCol),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: widget.onOpenLedger,
                        borderRadius: BorderRadius.circular(10),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: PartnerTheme.primaryEmerald.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.south_west_rounded,
                                size: 14,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'পাওনা',
                                    style: TextStyle(fontSize: 10.5, color: mutedCol),
                                  ),
                                  Text(
                                    _mask(totalReceivable),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(width: 1, height: 32, color: borderCol),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: widget.onOpenSupplierDues ?? widget.onOpenLedger,
                        borderRadius: BorderRadius.circular(10),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: PartnerTheme.dangerRose.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.north_east_rounded,
                                size: 14,
                                color: PartnerTheme.dangerRose,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'দেনা',
                                    style: TextStyle(fontSize: 10.5, color: mutedCol),
                                  ),
                                  Text(
                                    _mask(totalPayable),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Two Soft Pill Cards Side-by-Side (মোট আয় | মোট ব্যয় | সঞ্চয়)
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenIncomeReport ?? widget.onOpenMonthlyReport,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: PartnerTheme.primaryEmerald.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.trending_up_rounded,
                            size: 18,
                            color: PartnerTheme.primaryEmerald,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'মোট আয়',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _mask(monthlyIncome),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: PartnerTheme.primaryEmerald,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenExpenseReport ?? widget.onOpenExpense,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: PartnerTheme.dangerRose.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            size: 18,
                            color: PartnerTheme.dangerRose,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'মোট ব্যয়',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _mask(monthlyExpense),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: PartnerTheme.dangerRose,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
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

          // 4. Featured Budget & Savings Card (PFEMS + MyGP Teal Card)
          InkWell(
            onTap: openBudget,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'মাসিক বাজেট ও সঞ্চয়',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '${PartnerFinanceService.toBn(budgetSummary.pct.round())}% শেষ',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'বাজেট: ${PartnerFinanceService.formatTaka(budgetSummary.totalLimit)} • বাকি: ${PartnerFinanceService.formatTaka(budgetRemaining.clamp(0, double.infinity))} • সঞ্চয়: ${PartnerFinanceService.formatTaka(netSavings)}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: budgetPct / 100.0,
                      minHeight: 7,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'বাজেট বিবরণী দেখুন',
                      style: TextStyle(
                        color: Color(0xFF0F766E),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 5. Personal Services (সেবা ও সার্ভিস — বাজেট/রিপোর্ট/ব্যাংক হিসাব ট্যাবে রয়েছে)
          const Text(
            'সেবা ও সার্ভিস',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 0.88,
            children: [
              _personalActionTile(
                icon: Icons.shopping_bag_rounded,
                color: PartnerTheme.primaryBlue,
                label: 'শপিং',
                cardBg: cardBg,
                borderCol: borderCol,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PersonalShoppingScreen()),
                ),
              ),
              _personalActionTile(
                icon: Icons.medical_services_rounded,
                color: const Color(0xFF0D9488),
                label: 'ডাক্তার সিরিয়াল',
                cardBg: cardBg,
                borderCol: borderCol,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PersonalDoctorBookingScreen()),
                ),
              ),
              _personalActionTile(
                icon: Icons.home_work_rounded,
                color: const Color(0xFFEA580C),
                label: 'বাসা ভাড়া',
                cardBg: cardBg,
                borderCol: borderCol,
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('বাসা ভাড়া (To-Let) সেবা শীঘ্রই লাইভ হচ্ছে!'),
                  ),
                ),
              ),
              _personalActionTile(
                icon: Icons.work_outline_rounded,
                color: const Color(0xFF7C3AED),
                label: 'চাকরির খবর',
                cardBg: cardBg,
                borderCol: borderCol,
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('সর্বশেষ চাকরির খবর ও বিজ্ঞপ্তি শীঘ্রই যুক্ত হচ্ছে!'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 6. হট প্রোডাক্টস (Hot Products showcase below Quick Actions)
          _buildPersonalHomeShowcase(
            context: context,
            cardBg: cardBg,
            borderCol: borderCol,
            mutedCol: mutedCol,
          ),
        ],
      ),
    ),
        ),
      ],
    );
  }

  Widget _buildPersonalLiveSearchResults({
    required BuildContext context,
    required String query,
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
    required VoidCallback onOpenBudget,
  }) {
    final qLow = query.toLowerCase();
    final matchedProducts = PartnerFinanceService.products
        .where(
          (p) =>
              p.isActive &&
              (p.name.toLowerCase().contains(qLow) ||
                  p.category.toLowerCase().contains(qLow)),
        )
        .take(10)
        .toList();

    final quickShortcuts = [
      (
        title: 'শপিং ও দোকান — "$query" খুঁজুন',
        sub: 'সব দোকান ও পণ্যের মধ্যে খুঁজুন',
        icon: Icons.shopping_bag_rounded,
        color: PartnerTheme.primaryBlue,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PersonalShoppingScreen(initialQuery: query),
          ),
        ),
      ),
      if ('ডাক্তার সিরিয়াল doctor মেডিসিন শিশু হৃদরোগ গাইনি চর্ম'
          .toLowerCase()
          .contains(qLow))
        (
          title: 'ডাক্তার সিরিয়াল বুকিং',
          sub: 'বিশেষজ্ঞ ডাক্তার খুঁজুন ও সিরিয়াল নিন',
          icon: Icons.medical_services_rounded,
          color: const Color(0xFF0D9488),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const PersonalDoctorBookingScreen(),
            ),
          ),
        ),
      if ('বাজেট budget সঞ্চয় খরচ'.toLowerCase().contains(qLow))
        (
          title: 'ব্যক্তিগত বাজেট ও সঞ্চয়',
          sub: 'মাসিক বাজেট ও খরচের হিসাব',
          icon: Icons.pie_chart_outline_rounded,
          color: const Color(0xFF7C3AED),
          onTap: onOpenBudget,
        ),
      if ('ওয়ালেট ক্যাশব্যাক কমিশন wallet'.toLowerCase().contains(qLow))
        (
          title: 'ক্যাশব্যাক ও ওয়ালেট',
          sub: 'ক্যাশব্যাক, রেফারেল কমিশন ও উত্তোলন',
          icon: Icons.account_balance_wallet_rounded,
          color: const Color(0xFFEA580C),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const PersonalWalletReportScreen(),
            ),
          ),
        ),
      if ('টিম রেফারেল team referral'.toLowerCase().contains(qLow))
        (
          title: 'রেফারেল ম্যানেজমেন্ট',
          sub: '৩ জেনারেশন রেফারেল টিম ও কমিশন',
          icon: Icons.groups_3_rounded,
          color: const Color(0xFF4F46E5),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const PersonalTeamManagementScreen(),
            ),
          ),
        ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ...quickShortcuts.map(
          (s) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderCol),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: s.color.withValues(alpha: 0.12),
                child: Icon(s.icon, color: s.color, size: 20),
              ),
              title: Text(
                s.title,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                s.sub,
                style: TextStyle(fontSize: 11, color: mutedCol),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: s.onTap,
            ),
          ),
        ),
        if (matchedProducts.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'মিলে যাওয়া পণ্য (${PartnerFinanceService.toBn(matchedProducts.length)}টি)',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          ...matchedProducts.map(
            (p) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.shopping_bag_outlined,
                  color: PartnerTheme.primaryBlue,
                ),
                title: Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  p.category,
                  style: TextStyle(fontSize: 11, color: mutedCol),
                ),
                trailing: Text(
                  PartnerFinanceService.formatTaka(p.sellPrice),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: PartnerTheme.primaryBlue,
                  ),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        PersonalShoppingScreen(initialQuery: p.name),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPersonalHomeShowcase({
    required BuildContext context,
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
  }) {
    final hotProducts = PartnerFinanceService.products
        .where((p) => p.isActive)
        .take(6)
        .toList();

    const featuredDoctors = [
      (
        name: 'ডা. মাহমুদ হাসান',
        degree: 'MBBS, FCPS (Medicine)',
        spec: 'মেডিসিন বিশেষজ্ঞ',
        rating: '৪.৯',
        fee: '৳৭০০',
        chamber: 'পপুলার ডায়াগনস্টিক',
      ),
      (
        name: 'ডা. ফারজানা রহমান',
        degree: 'MBBS, DCH, FCPS',
        spec: 'শিশু বিশেষজ্ঞ',
        rating: '৪.৮',
        fee: '৳৬০০',
        chamber: 'ইবনে সিনা',
      ),
      (
        name: 'ডা. তারেক আজিজ',
        degree: 'MBBS, MD (Cardiology)',
        spec: 'হৃদরোগ বিশেষজ্ঞ',
        rating: '৪.৯',
        fee: '৳১,০০০',
        chamber: 'ল্যাবএইড',
      ),
      (
        name: 'ডা. নুসরাত জাহান',
        degree: 'MBBS, FCPS (Gynae)',
        spec: 'গাইনি ও প্রসূতি',
        rating: '৪.৮',
        fee: '৳৮০০',
        chamber: 'স্কয়ার হাসপাতাল',
      ),
    ];

    final otherServices = [
      (
        title: 'রেফারেল ওয়ালেট ও ক্যাশব্যাক',
        sub: 'কেনাকাটা ও রেফারেল থেকে আয় সরাসরি ওয়ালেটে',
        colors: const [Color(0xFFEA580C), Color(0xFFF59E0B)],
        icon: Icons.account_balance_wallet_rounded,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const PersonalWalletReportScreen(),
          ),
        ),
      ),
      (
        title: '৩ জেনারেশন টিম নেটওয়ার্ক',
        sub: 'আপনার টিমের সদস্য ও অর্জিত কমিশন দেখুন',
        colors: const [Color(0xFF4F46E5), Color(0xFF7C3AED)],
        icon: Icons.groups_3_rounded,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const PersonalTeamManagementScreen(),
          ),
        ),
      ),
      (
        title: 'দোকান ও হোম ডেলিভারি',
        sub: 'বিভাগ ও জেলা অনুযায়ী পছন্দের দোকান খুঁজুন',
        colors: const [Color(0xFF0066CC), Color(0xFF0095D9)],
        icon: Icons.local_shipping_rounded,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PersonalShoppingScreen()),
        ),
      ),
    ];

    final newLaunches = PartnerFinanceService.products
        .where((p) => p.isActive)
        .toList()
        .reversed
        .take(5)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── 0. নতুন লঞ্চ হলো (সবার আগে নতুন পণ্য ও সেবা) ──
        Row(
          children: [
            const Icon(
              Icons.new_releases_rounded,
              size: 18,
              color: PartnerTheme.primaryBlue,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'নতুন লঞ্চ হলো (নতুন পণ্য ও সেবা)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalShoppingScreen(),
                ),
              ),
              child: const Text(
                'সব দেখুন ›',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PartnerTheme.primaryBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 112,
          child: newLaunches.isEmpty
              ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0A3D7A), Color(0xFF0057FF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.rocket_launch_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'নতুন পণ্য বা সেবা সবার আগে এখানে!',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'অ্যাডমিন বা ব্যবসায়িক অ্যাকাউন্ট থেকে নতুন কিছু লঞ্চ হলেই সবার আগে এখানে দেখা যাবে।',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: newLaunches.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final p = newLaunches[i];
                    final imgPath =
                        (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                            ? p.imageAsset!
                            : PartnerFinanceService.defaultImageForProduct(
                                p.name,
                                p.category,
                              );
                    return InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              PersonalShoppingScreen(initialQuery: p.name),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 225,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color:
                                PartnerTheme.primaryBlue.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 72,
                                height: 86,
                                child: ProductImageThumb(imagePath: imgPath),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PartnerTheme.primaryBlue,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'নতুন লঞ্চ',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    p.category,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: mutedCol,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    PartnerFinanceService.formatTaka(
                                      p.sellPrice,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 16),

        // ── A. হট প্রোডাক্টস ──
        Row(
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              size: 18,
              color: Color(0xFFEA580C),
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'হট প্রোডাক্টস',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalShoppingScreen(),
                ),
              ),
              child: const Text(
                'সব দেখুন ›',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PartnerTheme.primaryBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (hotProducts.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderCol),
            ),
            child: Text(
              'নতুন হট প্রোডাক্ট যুক্ত হলেই এখানে দেখা যাবে',
              style: TextStyle(fontSize: 12, color: mutedCol),
            ),
          )
        else
          SizedBox(
            height: 188,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: hotProducts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final p = hotProducts[i];
                final imgPath =
                    (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                        ? p.imageAsset!
                        : PartnerFinanceService.defaultImageForProduct(
                            p.name,
                            p.category,
                          );
                return InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PersonalShoppingScreen(initialQuery: p.name),
                    ),
                  ),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 138,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFEA580C).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(11),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: double.infinity,
                                  child: ProductImageThumb(imagePath: imgPath),
                                ),
                              ),
                              Positioned(
                                top: 5,
                                left: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEA580C),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'HOT',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          PartnerFinanceService.formatTaka(p.sellPrice),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 16),

        // ── B. ডাক্তার সিরিয়াল ──
        Row(
          children: [
            const Icon(
              Icons.medical_services_rounded,
              size: 17,
              color: Color(0xFF0D9488),
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'বিশেষজ্ঞ ডাক্তার সিরিয়াল',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalDoctorBookingScreen(),
                ),
              ),
              child: const Text(
                'সব ডাক্তার ›',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PartnerTheme.primaryBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 142,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: featuredDoctors.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final d = featuredDoctors[i];
              return InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PersonalDoctorBookingScreen(),
                  ),
                ),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 204,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor:
                                const Color(0xFF0D9488).withValues(alpha: 0.14),
                            child: const Icon(
                              Icons.person_rounded,
                              size: 18,
                              color: Color(0xFF0D9488),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  d.degree,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: mutedCol,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  d.spec,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded,
                              size: 13, color: Colors.amber),
                          const SizedBox(width: 2),
                          Text(
                            '${d.rating} • ${d.chamber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: mutedCol,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'ভিজিট ${d.fee}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: PartnerTheme.primaryEmerald,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: PartnerTheme.primaryBlue,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'সিরিয়াল নিন',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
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
        const SizedBox(height: 16),

        // ── C. অন্যান্য সেবা ও অফার স্লাইডার ──
        const Text(
          'অন্যান্য সেবা ও অফার',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: otherServices.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final s = otherServices[i];
              return InkWell(
                onTap: s.onTap,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 235,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: s.colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.sub,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Colors.white.withValues(alpha: 0.92),
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(s.icon, color: Colors.white, size: 22),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _personalActionTile({
    required IconData icon,
    required Color color,
    required String label,
    required Color cardBg,
    required Color borderCol,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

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

    final effRange = _effectiveRange;
    final effPeriod = _effectivePeriodKey;

    final totalBalance = PartnerFinanceService.totalBalance;
    final monthlySales = PartnerFinanceService.salesForPeriod(
      effPeriod,
      startDate: effRange?.start,
      endDate: effRange?.end,
    );
    final monthlyPurchases = PartnerFinanceService.purchasesForPeriod(
      effPeriod,
      startDate: effRange?.start,
      endDate: effRange?.end,
    );
    final totalPurchaseCount = PartnerFinanceService.purchaseCountForPeriod(
      effPeriod,
      startDate: effRange?.start,
      endDate: effRange?.end,
    );
    final monthlyExpense = PartnerFinanceService.expenseForPeriod(
      effPeriod,
      startDate: effRange?.start,
      endDate: effRange?.end,
    );
    final monthlyNetProfit = PartnerFinanceService.netProfitForPeriod(
      effPeriod,
      startDate: effRange?.start,
      endDate: effRange?.end,
    );
    final totalReceivable = PartnerFinanceService.totalCustomerDues;
    final totalPayable = PartnerFinanceService.totalSupplierPayables;

    if (AuthService.isPersonalAccount) {
      return _buildPersonalHome(
        context: context,
        isDark: isDark,
        cardBg: cardBg,
        borderCol: borderCol,
        mutedCol: mutedCol,
        totalBalance: totalBalance,
        monthlyIncome: PartnerFinanceService.incomeForPeriod(
          effPeriod,
          startDate: effRange?.start,
          endDate: effRange?.end,
        ),
        monthlyExpense: monthlyExpense,
        totalReceivable: totalReceivable,
        totalPayable: totalPayable,
      );
    }
    final totalInvoicesCount = PartnerFinanceService.invoiceCountForPeriod(
      effPeriod,
      startDate: effRange?.start,
      endDate: effRange?.end,
    );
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
          // ── Date Filter Model ABOVE Total Balance Card (দিন | মাস | বছর | সব সময় | কাস্টম) ──
          // ── Period Tabs (দিন | মাস | বছর | কাস্টম) above মোট ব্যালেন্স ──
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
                          _periodMode = key;
                          _anchor = DateTime.now();
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                      decoration: BoxDecoration(
                        color: _periodMode == key ? PartnerTheme.primaryBlue : cardBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _periodMode == key ? PartnerTheme.primaryBlue : borderCol,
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
                              color: _periodMode == key ? Colors.white : PartnerTheme.brandOrange,
                            ),
                            const SizedBox(width: 2),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _periodMode == key ? Colors.white : null,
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
          const SizedBox(height: 10),

          // ── Balance Card (Clean Home Card; taps open AccountManagementScreen) ──
          InkWell(
            onTap: widget.onOpenAccounts,
            borderRadius: BorderRadius.circular(22),
            child: Container(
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
                              fontWeight: FontWeight.w600,
                            ),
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
                        ],
                      ),
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'বিস্তারিত',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _mask(totalBalance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ── Row 1: মোট বিক্রি & ক্রয় (Business accounts) ────────────────
          if (!AuthService.isPersonalAccount) ...[
            Row(
              children: [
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
                                fontWeight: FontWeight.w700,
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
                Expanded(
                  child: InkWell(
                    onTap: widget.onOpenPurchase ?? widget.onOpenPurchaseOrExpense,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF4F46E5).withValues(alpha: 0.14)
                            : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF4F46E5).withValues(alpha: 0.35)
                              : const Color(0xFFC7D2FE),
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
                                    color: Color(0xFF4F46E5),
                                    shape: BoxShape.circle),
                                child: const Icon(Icons.add_shopping_cart_rounded,
                                    size: 11, color: Colors.white),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'ক্রয়',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? const Color(0xFFA5B4FC)
                                        : const Color(0xFF4338CA)),
                              ),
                              const Spacer(),
                              Text(
                                  '${PartnerFinanceService.toBn(totalPurchaseCount)}টি ›',
                                  style: TextStyle(fontSize: 10, color: mutedCol)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _mask(monthlyPurchases),
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF312E81)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],

          // ── Row 2: পাওনা & দেনা (আলাদা আলাদা কার্ড) ─────────────────────
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenLedger,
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
                              padding: const EdgeInsets.all(3.5),
                              decoration: const BoxDecoration(
                                  color: Color(0xFF059669),
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.arrow_downward_rounded,
                                  size: 11, color: Colors.white),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'পাওনা',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFF047857)),
                            ),
                            const Spacer(),
                            Icon(Icons.chevron_right_rounded,
                                size: 15, color: mutedCol),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _mask(totalReceivable),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF065F46)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenSupplierDues ?? widget.onOpenLedger,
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
                              child: const Icon(Icons.arrow_upward_rounded,
                                  size: 11, color: Colors.white),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'দেনা',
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
                        Text(
                          _mask(totalPayable),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF92400E)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Row 3: ব্যয় & নিট আয় (পাশাপাশি দুটি কার্ড) ──────────────────
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenExpenseReport ?? widget.onOpenMonthlyReport,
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
                              padding: const EdgeInsets.all(3.5),
                              decoration: const BoxDecoration(
                                  color: Color(0xFFD32F2F),
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.remove,
                                  size: 11, color: Colors.white),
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
                            Icon(Icons.chevron_right_rounded,
                                size: 15, color: mutedCol),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _mask(monthlyExpense),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFFB71C1C)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: widget.onOpenMonthlyReport,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? PartnerTheme.primaryEmerald.withValues(alpha: 0.14)
                          : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? PartnerTheme.primaryEmerald.withValues(alpha: 0.35)
                            : const Color(0xFFA7F3D0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3.5),
                              decoration: BoxDecoration(
                                  color: monthlyNetProfit >= 0
                                      ? PartnerTheme.primaryEmerald
                                      : PartnerTheme.dangerRose,
                                  shape: BoxShape.circle),
                              child: Icon(
                                monthlyNetProfit >= 0
                                    ? Icons.trending_up_rounded
                                    : Icons.trending_down_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'নিট আয়',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFF047857)),
                            ),
                            const Spacer(),
                            Icon(Icons.chevron_right_rounded,
                                size: 15, color: mutedCol),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _hideBalance
                              ? '৳ •••••'
                              : (monthlyNetProfit < 0
                                  ? '-${PartnerFinanceService.formatTaka(monthlyNetProfit.abs())}'
                                  : PartnerFinanceService.formatTaka(monthlyNetProfit)),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: monthlyNetProfit >= 0
                                  ? (isDark ? Colors.white : const Color(0xFF065F46))
                                  : PartnerTheme.dangerRose),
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
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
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
                          : def.key == 'staff_report'
                              ? () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const StaffReportScreen(),
                                    ),
                                  )
                              : def.key == 'referral_dashboard'
                                  ? () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const BusinessReferralDashboardScreen(),
                                        ),
                                      )
                                  : def.key == 'sms_dashboard'
                                      ? () => Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const SmsDashboardScreen(),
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
                      TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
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
                                fontWeight: FontWeight.w600,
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
                            fontSize: 15, fontWeight: FontWeight.w600),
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
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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

// ── Personal Home Promotional Banner Slider (Admin-Managed Ready) ────────────
class _PersonalBannerSlider extends StatefulWidget {
  final VoidCallback onTapShopping;
  final VoidCallback onTapDoctor;
  final VoidCallback onTapWallet;

  const _PersonalBannerSlider({
    required this.onTapShopping,
    required this.onTapDoctor,
    required this.onTapWallet,
  });

  @override
  State<_PersonalBannerSlider> createState() => _PersonalBannerSliderState();
}

class _PersonalBannerSliderState extends State<_PersonalBannerSlider> {
  final PageController _pageCtrl = PageController(viewportFraction: 1.0);
  int _index = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = [
      (
        title: 'প্রিয়ডিল স্পেশাল শপিং ডিল',
        sub: 'আপনার এলাকার পছন্দের দোকান থেকে কেনাকাটায় ক্যাশব্যাক পান',
        badge: 'ক্যাশব্যাক অফার',
        icon: Icons.shopping_bag_rounded,
        colors: const [Color(0xFF0066CC), Color(0xFF0095D9)],
        onTap: widget.onTapShopping,
      ),
      (
        title: 'ঘরে বসেই ডাক্তার সিরিয়াল',
        sub: 'মেডিসিন, শিশু, হৃদরোগসহ সকল বিশেষজ্ঞ ডাক্তার বুকিং করুন',
        badge: 'ডাক্তার বুকিং',
        icon: Icons.medical_services_rounded,
        colors: const [Color(0xFF0D9488), Color(0xFF059669)],
        onTap: widget.onTapDoctor,
      ),
      (
        title: 'রেফার করে আয় করুন',
        sub: '৩ জেনারেশন টিম কমিশন ও শপিং ক্যাশব্যাক সরাসরি ওয়ালেটে',
        badge: 'রেফারেল ওয়ালেট',
        icon: Icons.account_balance_wallet_rounded,
        colors: const [Color(0xFFEA580C), Color(0xFFF59E0B)],
        onTap: widget.onTapWallet,
      ),
    ];

    return Column(
      children: [
        SizedBox(
          height: 112,
          child: PageView.builder(
            controller: _pageCtrl,
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) {
              final s = slides[i];
              return InkWell(
                onTap: s.onTap,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: s.colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                s.badge,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              s.sub,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.92),
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(s.icon, color: Colors.white, size: 28),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 7),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(slides.length, (i) {
            final active = i == _index;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: active
                    ? PartnerTheme.primaryBlue
                    : PartnerTheme.primaryBlue.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ],
    );
  }
}
