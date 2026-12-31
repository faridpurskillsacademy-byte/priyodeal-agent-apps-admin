import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/photo_crop_dialog.dart';
import '../main.dart';
import 'home_ledger_tab.dart';
import 'pos_tab_screen.dart';
import 'online_tab_screen.dart';
import 'personal_budget_screen.dart';
import 'personal_services_screens.dart';
import 'profile_tab_screen.dart';
import 'all_modules_screen.dart';
import 'purchase_screen.dart';
import 'dena_pawna_screen.dart';
import 'inventory_screen.dart';
import 'cash_book_screen.dart';
import 'financial_statement_screen.dart';
import 'account_management_screen.dart';
import 'account_history_screen.dart';
import 'purchase_expense_history_screen.dart';
import 'cash_closing_screen.dart';
import 'voice_quick_entry_screen.dart';
import 'return_screen.dart';
import 'profit_loss_report_screen.dart';
import 'sales_ledger_screen.dart';
import 'transfer_screen.dart';
import 'shop_expense_screen.dart';
import 'shop_qr_screen.dart';
import 'doctor_dashboard_screen.dart';
import 'role_dashboards.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _tabIndex = 0; // 0 = হোম, 1 = POS, 2 = অনলাইন, 3 = প্রোফাইল
  // Personal account: only হোম (0) + প্রোফাইল (1) tabs exist.
  bool get _isPersonal => AuthService.isPersonalAccount;
  bool _isDoctor = false;
  String? _serviceRole; // 'tour' | 'house_rent' | null

  @override
  void initState() {
    super.initState();
    // Role from the server profile immediately — no business-dashboard
    // flash for doctor/tour/house-rent logins.
    final acc = AuthService.cachedAccount;
    _isDoctor = acc?.isDoctor ?? false;
    _serviceRole = (acc?.isTour ?? false)
        ? 'tour'
        : ((acc?.isHouseRent ?? false) ? 'house_rent' : null);
    PartnerFinanceService.revision.addListener(_onData);
    // Doctor / tour / house-rent dashboards load their own data; the
    // merchant ERP refresh calls merchant-only APIs and must not run
    // for them ('Merchant (Business) account required' on login).
    if (!_isDoctor && _serviceRole == null) {
      PartnerFinanceService.refresh();
    }
    ProfilePhotoStore.load(forceReload: true);
    AppLocationStore.load();
    _checkDoctorMode();
  }

  Future<void> _checkDoctorMode() async {
    final doc = await DoctorAccountStore.isCurrentAccountDoctor();
    final srv = await ServiceRoleStore.currentServiceRole();
    // Legacy heal: accounts registered by old builds were stored on the
    // server as 'business' with the role only on this device. Push the
    // real role to the server once so every device routes correctly.
    final acc = AuthService.cachedAccount;
    final heal = (acc != null && acc.isBusiness)
        ? (doc ? 'doctor' : srv)
        : null;
    if (heal != null) {
      try {
        await ApiService.post('profile/update', {'account_type': heal});
        await AuthService.currentAccount();
      } catch (_) {}
    }
    // Server role is truth: local store may add doctor/service mode
    // (legacy heal) but must never remove a server doctor/service role.
    final serverDoc = AuthService.cachedAccount?.isDoctor ?? false;
    final nextDoc = doc || serverDoc;
    final nextSrv = nextDoc ? null : (srv ?? _serviceRole);
    if (mounted && (nextDoc != _isDoctor || nextSrv != _serviceRole)) {
      setState(() {
        _isDoctor = nextDoc;
        _serviceRole = nextSrv;
      });
    }
  }

  @override
  void dispose() {
    PartnerFinanceService.revision.removeListener(_onData);
    super.dispose();
  }

  void _onData() {
    if (mounted) setState(() {});
  }

  void _showToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
        backgroundColor: PartnerTheme.primaryBlue,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  void _openOutletSwitcher() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'আউটলেট ও শাখা নির্বাচন',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const Divider(),
            ...PartnerFinanceService.outlets.map((o) {
              final selected = o.name == PartnerFinanceService.activeOutletName;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                selected: selected,
                leading: const Icon(
                  Icons.storefront_outlined,
                  color: PartnerTheme.primaryBlue,
                ),
                title: Text(
                  o.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  o.location,
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: Text(
                  PartnerFinanceService.formatTaka(o.salesTotal),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: PartnerTheme.primaryBlue,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ApiService.showNotice(ApiPendingException().message);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openPurchaseOrExpenseChoice() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ক্রয়, খরচ ও আলাদা হিস্ট্রি',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _choiceTile(
                  icon: Icons.shopping_bag_outlined,
                  color: PartnerTheme.primaryBlue,
                  title: 'পণ্য ক্রয়',
                  subtitle: 'সাপ্লায়ার থেকে মালামাল স্টক ইন',
                  onTap: () {
                    Navigator.pop(ctx);
                    _push(const PurchaseScreen());
                  },
                ),
                const SizedBox(width: 8),
                _choiceTile(
                  icon: Icons.money_off_csred_outlined,
                  color: PartnerTheme.dangerRose,
                  title: 'দোকান খরচ',
                  subtitle: 'ভাড়া, বেতন, বিদ্যুৎ বিল ও উত্তোলন',
                  onTap: () {
                    Navigator.pop(ctx);
                    _openExpenseSheet();
                  },
                ),
                const SizedBox(width: 8),
                _choiceTile(
                  icon: Icons.receipt_long_outlined,
                  color: const Color(0xFF0D9488),
                  title: 'আলাদা হিস্ট্রি',
                  subtitle: 'ক্রয় ও খরচের আলাদা সম্পূর্ণ হিসাব',
                  onTap: () {
                    Navigator.pop(ctx);
                    _push(const PurchaseExpenseHistoryScreen());
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openCashBookOrCloseChoice() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'দৈনিক হিসাব ও মিলাই',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _choiceTile(
                  icon: Icons.menu_book_outlined,
                  color: const Color(0xFFD97706),
                  title: 'দৈনিক ক্যাশ বই',
                  subtitle: 'সমস্ত আয়-ব্যয় ও তারিখভিত্তিক হিসাব',
                  onTap: () {
                    Navigator.pop(ctx);
                    _push(const CashBookScreen());
                  },
                ),
                const SizedBox(width: 10),
                _choiceTile(
                  icon: Icons.calculate_outlined,
                  color: PartnerTheme.primaryEmerald,
                  title: 'ক্যাশবক্স মিলাই',
                  subtitle: 'ক্যাশ গণনা ও মালিকের উত্তোলন সমন্বয়',
                  onTap: () {
                    Navigator.pop(ctx);
                    _push(const CashClosingScreen());
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openVoiceOrNotesChoice() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ভয়েস ও নোটস',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _choiceTile(
                  icon: Icons.mic_rounded,
                  color: PartnerTheme.primaryBlue,
                  title: 'ভয়েস ও দ্রুত এন্ট্রি',
                  subtitle: 'মুখে বলে বা ১ ক্লিকে দ্রুত বিক্রি-খরচ এন্ট্রি',
                  onTap: () {
                    Navigator.pop(ctx);
                    _push(const VoiceQuickEntryScreen());
                  },
                ),
                const SizedBox(width: 10),
                _choiceTile(
                  icon: Icons.checklist_rounded,
                  color: const Color(0xFF0D9488),
                  title: 'ব্যবসার নোট',
                  subtitle: 'বাজার ও কাজের চেকলিস্ট',
                  onTap: () {
                    Navigator.pop(ctx);
                    _openBusinessNotesModal();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _choiceTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF6F9FE),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? const Color(0xFF28354E) : const Color(0xFFE6EBF4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: 0.14),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _pushAllModulesScreen() {
    _push(
      Scaffold(
        appBar: AppBar(
          title: Text(_isPersonal ? 'সব মডিউল' : 'সব ERP ও ব্যবসায়িক মডিউল'),
        ),
        body: AllModulesScreen(
          onOpenPosSale: () {
            Navigator.pop(context);
            setState(() => _tabIndex = 1);
          },
          onOpenPurchase: () => _push(const PurchaseScreen()),
          onOpenOrders: () {
            Navigator.pop(context);
            setState(() => _tabIndex = 2);
          },
          onOpenQuotation: _openQuotationSheet,
          onOpenStock: () => _push(const BusinessInventoryScreen()),
          onOpenParties: () => _push(const DenaPawnaScreen()),
          onOpenGroupTagada: () =>
              _push(const DenaPawnaScreen(openGroupSmsMode: true)),
          onOpenExpense: _openExpenseSheet,
          onOpenCashClose: _openCashCloseSheet,
          onOpenReports: () => _push(const FinancialStatementScreen()),
          onOpenAccounts: () => _push(const AccountManagementScreen()),
          onOpenStaffRoles: _openStaffRolesSheet,
          onOpenNotes: _openBusinessNotesModal,
          onOpenQr: _openQrModal,
          onOpenCashBook: () => _push(const CashBookScreen()),
        ),
      ),
    );
  }

  void _openExpenseSheet() {
    if (AuthService.isPersonalAccount) {
      _push(
        const PersonalIncomeExpenseAddScreen(
          defaultIncome: false,
          saveDirectly: true,
        ),
      );
      return;
    }
    _push(const ShopExpenseScreen());
  }

  void _openCashCloseSheet() {
    _push(const CashClosingScreen());
  }

  void _openBusinessNotesModal() {
    final noteCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.82,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => StatefulBuilder(
          builder: (ctx, setModalState) => Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const Text(
                  'ব্যবসার নোট ও রিমাইন্ডার',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: noteCtrl,
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'নতুন বাজার বা কাজের নোট লিখুন...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        if (noteCtrl.text.trim().isEmpty) return;
                        ApiService.showNotice(ApiPendingException().message);
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(64, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'যোগ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: PartnerFinanceService.notes.isEmpty
                      ? const Center(
                          child: Text(
                            'এখনো কোনো নোট বা রিমাইন্ডার যোগ করা হয়নি',
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                        )
                      : ListView(
                          controller: scrollCtrl,
                          children: PartnerFinanceService.notes
                              .map(
                                (n) => CheckboxListTile(
                                  value: n.isDone,
                                  title: Text(
                                    n.text,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      decoration: n.isDone
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  onChanged: (v) async {
                                    n.isDone = v ?? false;
                                    await PartnerFinanceService.save();
                                    setModalState(() {});
                                  },
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openQuotationSheet() {
    final clientCtrl = TextEditingController(text: 'মেসার্স আল-আমিন ট্রেডার্স');
    final amtCtrl = TextEditingController(text: '12500');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'নতুন কোটেশন তৈরি',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: clientCtrl,
              decoration: const InputDecoration(
                labelText: 'ক্রেতা / প্রতিষ্ঠানের নাম',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'মোট মূল্য (৳)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showToast('কোটেশন তৈরি ও শেয়ার প্রস্তুত হয়েছে!');
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              child: const Text('PDF কোটেশন তৈরি করুন'),
            ),
          ],
        ),
      ),
    );
  }

  void _openStaffRolesSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'কর্মচারী ও রোল অ্যাক্সেস (ERP)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const Divider(),
            ...PartnerFinanceService.staffMembers.map(
              (s) => ListTile(
                dense: true,
                leading: CircleAvatar(child: Text(s.name[0])),
                title: Text(
                  s.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  s.permissionsSummary,
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: Chip(
                  label: Text(
                    s.role,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openQrModal() {
    _push(const ShopQrCodeScreen());
  }

  Future<void> _openAdminNotifications() async {
    List<Map<String, dynamic>> adminNotes = [];
    try {
      final res = await ApiService.get('notifications');
      adminNotes = ApiService.listOf(res, const ['notifications', 'data']);
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'নোটিফিকেশন',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const Divider(),
            if (adminNotes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28, horizontal: 12),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.notifications_none_rounded,
                        size: 40,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'কোনো নতুন নোটিফিকেশন নেই',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'অ্যাডমিন থেকে কোনো নোটিফিকেশন বা বার্তা পাঠানো হলে এখানে দেখা যাবে।',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.5, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: adminNotes.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final n = adminNotes[i];
                    final title =
                        apiStr(n, ['title', 'subject'], 'অ্যাডমিন নোটিফিকেশন');
                    final body = apiStr(n, ['message', 'body', 'description']);
                    final date = apiStr(n, ['created_at', 'date']);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFE0F2FE),
                        child: Icon(
                          Icons.notifications_active_outlined,
                          color: PartnerTheme.primaryBlue,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        date.isNotEmpty ? '$body\n$date' : body,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isDoctor || AuthService.isDoctorAccount) {
      return const DoctorDashboardScreen();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pendingCount = PartnerFinanceService.pendingOrderCount;
    final personal = _isPersonal;
    final tabIndex = _tabIndex.clamp(0, 3);

    return Scaffold(
      appBar: (!personal && tabIndex == 1)
          ? null
          : AppBar(
              toolbarHeight: 62,
              leadingWidth: 56,
              leading: Padding(
                padding: const EdgeInsets.only(left: 14, top: 10, bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => setState(() => _tabIndex = 3),
                  child: ValueListenableBuilder<Uint8List?>(
                    valueListenable: ProfilePhotoStore.bytesNotifier,
                    builder: (_, photoBytes, _) => Container(
                      padding: photoBytes != null
                          ? EdgeInsets.zero
                          : const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isDark
                              ? Colors.transparent
                              : const Color(0xFFE6EBF4),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: photoBytes != null
                          ? Image.memory(photoBytes, fit: BoxFit.cover)
                          : Image.asset(
                              'assets/images/app_logo.png',
                              fit: BoxFit.contain,
                            ),
                    ),
                  ),
                ),
              ),
              titleSpacing: 8,
              title: InkWell(
                onTap: personal ? null : _openOutletSwitcher,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                        children: [
                          TextSpan(
                            text: 'Priyo',
                            style: TextStyle(color: PartnerTheme.primaryBlue),
                          ),
                          TextSpan(
                            text: 'Deal',
                            style: TextStyle(color: PartnerTheme.brandOrange),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          personal
                              ? 'ব্যক্তিগত অ্যাকাউন্ট'
                              : PartnerFinanceService.activeOutletName
                                    .split(' (')
                                    .first,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (!personal)
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 15,
                            color: Colors.grey,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(
                    isDark
                        ? Icons.wb_sunny_outlined
                        : Icons.nightlight_outlined,
                    size: 20,
                    color: isDark ? Colors.amber : PartnerTheme.primaryBlue,
                  ),
                  tooltip: 'থিম পরিবর্তন',
                  onPressed: () => themeNotifier.value = isDark
                      ? ThemeMode.light
                      : ThemeMode.dark,
                ),
                if (!personal)
                  IconButton(
                    icon: const Icon(Icons.qr_code_2_rounded, size: 21),
                    onPressed: _openQrModal,
                  ),
                if (personal) AppLocationStore.compactButton(context),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      tooltip: 'নোটিফিকেশন',
                      icon: const Icon(
                        Icons.notifications_none_rounded,
                        size: 22,
                      ),
                      onPressed: _openAdminNotifications,
                    ),
                    if (!personal && pendingCount > 0)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: PartnerTheme.dangerRose,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 4),
              ],
            ),
      body: IndexedStack(
        index: tabIndex,
        children: [
          if (_isDoctor)
            const DoctorHomeDashboard()
          else if (_serviceRole == 'tour')
            const TourOrganizerHomeDashboard()
          else if (_serviceRole == 'house_rent')
            const HouseRentOwnerHomeDashboard()
          else
            HomeLedgerTab(
            onGoToPos: () => setState(() => _tabIndex = 1),
            onOpenAccounts: () => _push(const AccountManagementScreen()),
            onOpenAccountHistory: (type) =>
                _push(AccountHistoryScreen(accountType: type)),
            onOpenMonthlyReport: () => _push(
              personal
                  ? const PersonalIncomeExpenseReportScreen()
                  : const ProfitLossReportScreen(),
            ),
            onOpenIncomeReport: () => _push(
              personal
                  ? const PersonalIncomeExpenseReportScreen(
                      initialType: 'income',
                    )
                  : const FinancialStatementScreen(initialView: 'income'),
            ),
            onOpenExpenseReport: () => _push(
              personal
                  ? const PersonalIncomeExpenseReportScreen(
                      initialType: 'expense',
                    )
                  : const FinancialStatementScreen(initialView: 'expense'),
            ),
            onOpenSalesReport: () => _push(const SalesLedgerScreen()),
            onOpenStock: () => _push(const BusinessInventoryScreen()),
            onOpenLedger: () => _push(const DenaPawnaScreen(initialTab: 0)),
            onOpenSupplierDues: () =>
                _push(const DenaPawnaScreen(initialTab: 1)),
            onOpenPurchaseOrExpense: _openPurchaseOrExpenseChoice,
            onOpenPurchase: () => _push(const PurchaseScreen()),
            onOpenExpense: _openExpenseSheet,
            onOpenSaleReturn: () =>
                _push(const ReturnScreen(isPurchaseReturn: false)),
            onOpenPurchaseReturn: () =>
                _push(const ReturnScreen(isPurchaseReturn: true)),
            onOpenCashBookOrClose: _openCashBookOrCloseChoice,
            onOpenCashBook: () => _push(const CashBookScreen()),
            onOpenCashClose: _openCashCloseSheet,
            onOpenVoiceOrNotes: _openVoiceOrNotesChoice,
            onOpenVoiceEntry: () => _push(const VoiceQuickEntryScreen()),
            onOpenNotes: _openBusinessNotesModal,
            onOpenTransfer: () => _push(const AddTransferScreen()),
            onOpenOnlineShop: () => setState(() => _tabIndex = 2),
          ),
          if (personal)
            PersonalHisabTabScreen(
              onOpenBudget: () => _push(const PersonalBudgetScreen()),
              onOpenCashBook: () => _push(const CashBookScreen()),
              onOpenLedger: () => _push(const DenaPawnaScreen(initialTab: 0)),
              onOpenAccounts: () => _push(const AccountManagementScreen()),
              onOpenExpense: _openExpenseSheet,
              onOpenTransfer: () => _push(const AddTransferScreen()),
              onOpenReport: () =>
                  _push(const PersonalIncomeExpenseReportScreen()),
            ),
          if (personal) const PersonalDealsTabScreen(),
          if (!personal)
            SafeArea(
              bottom: false,
              child: PosTabScreen(onSaleCompleted: () => setState(() {})),
            ),
          if (!personal)
            OnlineTabScreen(onOrdersUpdated: () => setState(() {})),
          ProfileTabScreen(
            onSwitchOutlet: _openOutletSwitcher,
            onOpenQr: _openQrModal,
            onOpenStaffRoles: _openStaffRolesSheet,
            onOpenAllModules: _pushAllModulesScreen,
            onOpenNotes: _openBusinessNotesModal,
            onOpenCashClose: _openCashCloseSheet,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF151E32) : Colors.white,
          border: Border(
            top: BorderSide(
              color: isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4),
            ),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: tabIndex,
          onTap: (i) => setState(() => _tabIndex = i),
          type: BottomNavigationBarType.fixed,
          backgroundColor: isDark ? const Color(0xFF151E32) : Colors.white,
          selectedItemColor: PartnerTheme.primaryBlue,
          unselectedItemColor: Colors.grey,
          elevation: 0,
          selectedLabelStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'হোম',
            ),
            if (personal)
              const BottomNavigationBarItem(
                icon: Icon(Icons.account_balance_wallet_outlined),
                activeIcon: Icon(Icons.account_balance_wallet_rounded),
                label: 'হিসাব',
              ),
            if (personal)
              const BottomNavigationBarItem(
                icon: Icon(Icons.local_offer_outlined),
                activeIcon: Icon(Icons.local_offer_rounded),
                label: 'ডিল',
              ),
            if (!personal)
              const BottomNavigationBarItem(
                icon: Icon(Icons.point_of_sale_outlined),
                activeIcon: Icon(Icons.point_of_sale_rounded),
                label: 'POS',
              ),
            if (!personal)
              BottomNavigationBarItem(
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.local_shipping_outlined),
                    if (pendingCount > 0)
                      Positioned(
                        right: -6,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: PartnerTheme.dangerRose,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            PartnerFinanceService.toBn(pendingCount),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                activeIcon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.local_shipping_rounded),
                    if (pendingCount > 0)
                      Positioned(
                        right: -6,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: PartnerTheme.dangerRose,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            PartnerFinanceService.toBn(pendingCount),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                label: 'অনলাইন',
              ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'প্রোফাইল',
            ),
          ],
        ),
      ),
    );
  }
}
