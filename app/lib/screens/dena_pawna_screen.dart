import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import 'party_history_screen.dart';

class DenaPawnaScreen extends StatefulWidget {
  final int initialTab;
  final bool openGroupSmsMode;

  const DenaPawnaScreen({
    super.key,
    this.initialTab = 0,
    this.openGroupSmsMode = false,
  });

  @override
  State<DenaPawnaScreen> createState() => _DenaPawnaScreenState();
}

class _DenaPawnaScreenState extends State<DenaPawnaScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _dueFilter = 'all'; // all, has_due, settled
  bool _groupSelectMode = false;
  final Set<String> _selectedIds = {};

  Future<void> _exportParties(
    List<BusinessParty> list, {
    required bool isExcel,
  }) async {
    final rows = list.map((p) {
      return [
        p.name,
        p.phone,
        p.type == 'supplier' ? 'সাপ্লায়ার' : 'কাস্টমার',
        PartnerFinanceService.formatTaka(p.dueBalance.abs()),
      ];
    }).toList();
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'দেনা-পাওনা তালিকা (${PartnerFinanceService.activeOutletName})',
          subtitle:
              'মোট পাবো: ${PartnerFinanceService.formatTaka(PartnerFinanceService.totalCustomerDues)} • মোট দেবো: ${PartnerFinanceService.formatTaka(PartnerFinanceService.totalSupplierPayables)}',
          headers: const ['নাম', 'মোবাইল', 'ধরন', 'বাকি (৳)'],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'দেনা-পাওনা তালিকা (${PartnerFinanceService.activeOutletName})',
          subtitle:
              'মোট পাবো: ${PartnerFinanceService.formatTaka(PartnerFinanceService.totalCustomerDues)} • মোট দেবো: ${PartnerFinanceService.formatTaka(PartnerFinanceService.totalSupplierPayables)}',
          headers: const ['নাম', 'মোবাইল', 'ধরন', 'বাকি (৳)'],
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

  @override
  void initState() {
    super.initState();
    final isPersonal = AuthService.isPersonalAccount;
    final tabLen = isPersonal ? 2 : 3;
    _tabController = TabController(
      length: tabLen,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, tabLen - 1),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _groupSelectMode = widget.openGroupSmsMode;
    if (_groupSelectMode) {
      for (final p in PartnerFinanceService.parties.where(
        (p) => p.type == 'customer' && p.dueBalance > 0,
      )) {
        _selectedIds.add(p.id);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAddMemberPage() async {
    final defaultType = _tabController.index == 0
        ? 'customer'
        : (_tabController.index == 1 ? 'supplier' : 'employee');
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddMemberScreen(initialType: defaultType),
      ),
    );
    if (added == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final qLow = _searchQuery.toLowerCase();

    bool matchesDueFilter(BusinessParty p) {
      if (_dueFilter == 'has_due') return p.dueBalance.abs() > 0;
      if (_dueFilter == 'settled') return p.dueBalance.abs() == 0;
      return true;
    }

    final customers = PartnerFinanceService.parties
        .where(
          (p) =>
              p.type == 'customer' &&
              matchesDueFilter(p) &&
              (p.name.toLowerCase().contains(qLow) ||
                  p.phone.contains(_searchQuery)),
        )
        .toList();
    final suppliers = PartnerFinanceService.parties
        .where(
          (p) =>
              p.type == 'supplier' &&
              matchesDueFilter(p) &&
              (p.name.toLowerCase().contains(qLow) ||
                  p.phone.contains(_searchQuery)),
        )
        .toList();
    final employees = PartnerFinanceService.staffMembers
        .where(
          (s) =>
              s.name.toLowerCase().contains(qLow) ||
              s.role.toLowerCase().contains(qLow),
        )
        .toList();

    final isPersonal = AuthService.isPersonalAccount;
    final allCustomers = PartnerFinanceService.parties
        .where((p) => p.type == 'customer')
        .toList();
    final allSuppliers = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .toList();

    double totalReceivable = 0;
    double totalPayable = 0;
    if (_tabController.index == 0) {
      // কাস্টমার (বা পার্সোনাল 'পাবো' ট্যাব) — শুধু কাস্টমারের পাবো ও দেবো
      totalReceivable = allCustomers
          .where((p) => p.dueBalance > 0)
          .fold(0.0, (s, p) => s + p.dueBalance);
      totalPayable = allCustomers
          .where((p) => p.dueBalance < 0)
          .fold(0.0, (s, p) => s + p.dueBalance.abs());
    } else if (_tabController.index == 1) {
      // সাপ্লায়ার (বা পার্সোনাল 'দিবো' ট্যাব) — শুধু সাপ্লায়ারের পাবো ও দেবো
      totalReceivable = allSuppliers
          .where((p) => p.dueBalance > 0)
          .fold(0.0, (s, p) => s + p.dueBalance);
      totalPayable = allSuppliers
          .where((p) => p.dueBalance < 0)
          .fold(0.0, (s, p) => s + p.dueBalance.abs());
    } else {
      // কর্মচারী ট্যাব — শুধু কর্মচারীদের অগ্রিম (পাবো) ও বকেয়া বেতন (দেবো)
      final now = DateTime.now();
      for (final s in PartnerFinanceService.staffMembers) {
        final nameLow = s.name.trim().toLowerCase();
        final monthPays = PartnerFinanceService.transactions.where((t) {
          if (t.timestamp.year != now.year || t.timestamp.month != now.month) {
            return false;
          }
          final cLow = t.customerName.toLowerCase();
          final nLow = t.note.toLowerCase();
          final idMatch = t.partyId != null && t.partyId == s.id;
          final textMatch = nameLow.isNotEmpty &&
              (cLow.contains(nameLow) || nLow.contains(nameLow)) &&
              (cLow.contains('বেতন') ||
                  cLow.contains('অগ্রিম') ||
                  nLow.contains('বেতন') ||
                  nLow.contains('অগ্রিম') ||
                  nLow.contains('salary'));
          return idMatch || textMatch;
        }).toList();
        final paid = monthPays.fold(0.0, (sum, t) => sum + t.amount);
        final adv = monthPays
            .where((t) =>
                t.customerName.contains('অগ্রিম') || t.note.contains('অগ্রিম'))
            .fold(0.0, (sum, t) => sum + t.amount);
        final due =
            s.salary > 0 ? (s.salary - paid).clamp(0.0, double.infinity) : 0.0;
        final extraAdv =
            s.salary > 0 && paid > s.salary ? (paid - s.salary) : 0.0;
        totalReceivable += adv > 0 ? adv : extraAdv;
        totalPayable += due;
      }
      for (final p in PartnerFinanceService.parties
          .where((p) => p.type == 'employee')) {
        if (p.dueBalance > 0) {
          totalReceivable += p.dueBalance;
        } else if (p.dueBalance < 0) {
          totalPayable += p.dueBalance.abs();
        }
      }
    }

    final activeParties = _tabController.index == 1 ? suppliers : customers;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isPersonal ? 'দেনা-পাওনা (পাবো / দিবো)' : 'দেনা-পাওনা ও সদস্য',
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (_tabController.index == 0)
            IconButton(
              icon: Icon(
                _groupSelectMode ? Icons.check_box : Icons.campaign_rounded,
                color: PartnerTheme.brandOrange,
              ),
              tooltip: 'গ্রুপ তাগাদা',
              onPressed: () =>
                  setState(() => _groupSelectMode = !_groupSelectMode),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: PartnerTheme.primaryBlue,
          indicatorColor: PartnerTheme.primaryBlue,
          labelStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
          tabs: isPersonal
              ? [
                  Tab(
                    text:
                        'পাবো (${PartnerFinanceService.toBn(customers.length)})',
                  ),
                  Tab(
                    text:
                        'দিবো (${PartnerFinanceService.toBn(suppliers.length)})',
                  ),
                ]
              : [
                  Tab(
                    text:
                        'কাস্টমার (${PartnerFinanceService.toBn(customers.length)})',
                  ),
                  Tab(
                    text:
                        'সাপ্লায়ার (${PartnerFinanceService.toBn(suppliers.length)})',
                  ),
                  Tab(
                    text:
                        'কর্মচারী (${PartnerFinanceService.toBn(employees.length)})',
                  ),
                ],
        ),
      ),
      body: Column(
        children: [
          // Top Summary Header: মোট পাবো | মোট দেবো (Blue & Orange Brand Style)
          Container(
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        PartnerFinanceService.formatTaka(totalReceivable),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.brandOrange,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'মোট পাবো',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 38, color: borderCol),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        PartnerFinanceService.formatTaka(totalPayable),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'মোট দেবো',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Rounded Pill Search Bar + Circular Filter Icon + Circular Download Icon
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        alignment: Alignment.center,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) =>
                              setState(() => _searchQuery = v.trim()),
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'খোঁজ (নাম বা মোবাইল)',
                            hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: PartnerTheme.primaryBlue,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded,
                                        size: 17),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 11),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Circular Filter Button
                    PopupMenuButton<String>(
                      tooltip: 'ফিল্টার',
                      initialValue: _dueFilter,
                      onSelected: (v) => setState(() => _dueFilter = v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'all', child: Text('সব সদস্য')),
                        PopupMenuItem(
                            value: 'has_due', child: Text('শুধু বাকি আছে')),
                        PopupMenuItem(
                            value: 'settled', child: Text('পরিশোধিত (৳ ০)')),
                      ],
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _dueFilter != 'all'
                              ? PartnerTheme.primaryBlue.withValues(alpha: 0.14)
                              : (isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF1F5F9)),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          size: 20,
                          color: _dueFilter != 'all'
                              ? PartnerTheme.primaryBlue
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Circular Download Button (PDF / Excel)
                    PopupMenuButton<bool>(
                      tooltip: 'রিপোর্ট ডাউনলোড',
                      onSelected: (isExcel) =>
                          _exportParties(activeParties, isExcel: isExcel),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: false,
                          child: ListTile(
                            leading: Icon(Icons.picture_as_pdf_outlined,
                                color: PartnerTheme.brandOrange),
                            title: Text('PDF ডাউনলোড'),
                          ),
                        ),
                        PopupMenuItem(
                          value: true,
                          child: ListTile(
                            leading: Icon(Icons.table_chart_outlined,
                                color: PartnerTheme.primaryBlue),
                            title: Text('Excel ডাউনলোড'),
                          ),
                        ),
                      ],
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.download_rounded,
                          size: 20,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isPersonal
                      ? (_tabController.index == 0
                          ? 'মোট পাবো তালিকা: ${PartnerFinanceService.toBn(customers.length)} জন'
                          : 'মোট দিবো তালিকা: ${PartnerFinanceService.toBn(suppliers.length)} জন')
                      : (_tabController.index == 0
                          ? 'মোট কাস্টমার: ${PartnerFinanceService.toBn(customers.length)} জন'
                          : (_tabController.index == 1
                              ? 'মোট সাপ্লায়ার: ${PartnerFinanceService.toBn(suppliers.length)} জন'
                              : 'মোট কর্মচারী: ${PartnerFinanceService.toBn(employees.length)} জন')),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_groupSelectMode && _tabController.index == 0) ...[
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'SMS পাঠানোর API এখনো আসেনি (API pending)',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: Text(
                      'নির্বাচিত (${PartnerFinanceService.toBn(_selectedIds.length)}) জনে গ্রুপ তাগাদা SMS পাঠান',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.brandOrange,
                      minimumSize: const Size.fromHeight(40),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: isPersonal
                  ? [
                      _buildPartyList(customers, false),
                      _buildPartyList(suppliers, true),
                    ]
                  : [
                      _buildPartyList(customers, false),
                      _buildPartyList(suppliers, true),
                      _buildEmployeeList(employees),
                    ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddMemberPage,
        backgroundColor: PartnerTheme.brandOrange,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        child: const Icon(Icons.person_add_alt_1_rounded, size: 24),
      ),
    );
  }

  Widget _buildPartyList(List<BusinessParty> list, bool isSupplier) {
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final p = list[i];
        final due = p.dueBalance.abs();
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PartyHistoryScreen(party: p)),
              );
              if (mounted) setState(() {});
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  if (_groupSelectMode && !isSupplier)
                    Checkbox(
                      value: _selectedIds.contains(p.id),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selectedIds.add(p.id);
                          } else {
                            _selectedIds.remove(p.id);
                          }
                        });
                      },
                    ),
                  CircleAvatar(
                    backgroundColor:
                        (isSupplier
                                ? const Color(0xFF0284C7)
                                : PartnerTheme.primaryIndigo)
                            .withValues(alpha: 0.12),
                    backgroundImage:
                        (p.avatarPath != null && p.avatarPath!.isNotEmpty)
                        ? FileImage(File(p.avatarPath!))
                        : null,
                    child: (p.avatarPath != null && p.avatarPath!.isNotEmpty)
                        ? null
                        : Text(
                            p.name.isNotEmpty ? p.name[0] : 'স',
                            style: TextStyle(
                              color: isSupplier
                                  ? const Color(0xFF0284C7)
                                  : PartnerTheme.primaryIndigo,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          p.phone,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            PartnerFinanceService.formatTaka(due),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isSupplier
                                  ? PartnerTheme.primaryBlue
                                  : PartnerTheme.brandOrange,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isSupplier ? 'দেবো' : 'পাবো',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isSupplier
                                  ? PartnerTheme.primaryBlue
                                  : PartnerTheme.brandOrange,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Colors.grey,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openEmployeeWithPin(StaffMember s) async {
    const pinKey = 'employee_access_pin_v1';
    final prefs = await SharedPreferences.getInstance();
    final savedPin = prefs.getString(pinKey);
    if (!mounted) return;

    final pinCtrl = TextEditingController();
    String? errorMsg;
    final isSetup = savedPin == null || savedPin.isEmpty;

    final verified = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.lock_outline_rounded, color: PartnerTheme.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isSetup
                      ? 'কর্মচারী প্রোফাইল পিন সেট করুন'
                      : 'কর্মচারী প্রোফাইল পিন দিন',
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isSetup
                    ? '${s.name}-এর প্রোফাইল সুরক্ষিত রাখতে ৪ সংখ্যার একটি পিন সেট করুন।'
                    : '${s.name}-এর বেতন ও হিসাব দেখতে আপনার ৪ সংখ্যার পিন দিন।',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinCtrl,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                onChanged: (_) {
                  if (errorMsg != null) setDlg(() => errorMsg = null);
                },
                decoration: InputDecoration(
                  labelText: 'পিন নাম্বার',
                  hintText: '৪ সংখ্যার পিন',
                  errorText: errorMsg,
                  prefixIcon: const Icon(Icons.pin_outlined, size: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল'),
            ),
            ElevatedButton(
              onPressed: () async {
                final entered = pinCtrl.text.trim();
                if (entered.length < 4) {
                  setDlg(() => errorMsg = 'কমপক্ষে ৪ সংখ্যার পিন দিন');
                  return;
                }
                if (isSetup) {
                  await prefs.setString(pinKey, entered);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } else if (entered == savedPin) {
                  Navigator.pop(ctx, true);
                } else {
                  setDlg(() => errorMsg = 'ভুল পিন! আবার চেষ্টা করুন');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: PartnerTheme.primaryBlue,
                foregroundColor: Colors.white,
              ),
              child: Text(isSetup ? 'পিন সেভ ও প্রবেশ' : 'প্রবেশ করুন'),
            ),
          ],
        ),
      ),
    );
    pinCtrl.dispose();
    if (verified != true || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EmployeePaymentScreen(employee: s),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _buildEmployeeList(List<StaffMember> list) {
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'কোনো কর্মচারী পাওয়া যায়নি',
          style: TextStyle(fontSize: 13, color: Colors.grey),
        ),
      );
    }
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final s = list[i];
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _openEmployeeWithPin(s),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: PartnerTheme.primaryEmerald.withValues(
                      alpha: 0.14,
                    ),
                    backgroundImage:
                        (s.avatarPath != null && s.avatarPath!.isNotEmpty)
                        ? FileImage(File(s.avatarPath!))
                        : null,
                    child: (s.avatarPath != null && s.avatarPath!.isNotEmpty)
                        ? null
                        : Text(
                            s.name.isNotEmpty ? s.name[0] : 'ক',
                            style: const TextStyle(
                              color: PartnerTheme.primaryEmerald,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.permissionsSummary,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      s.role,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Colors.grey,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-Screen Add Member Page (কাস্টমার / সাপ্লায়ার / কর্মচারী)
// ─────────────────────────────────────────────────────────────────────────────
class AddMemberScreen extends StatefulWidget {
  final String initialType; // 'customer' | 'supplier' | 'employee'
  final BusinessParty? existingParty;
  final StaffMember? existingEmployee;

  const AddMemberScreen({
    super.key,
    this.initialType = 'customer',
    this.existingParty,
    this.existingEmployee,
  });

  bool get isEditMode => existingParty != null || existingEmployee != null;

  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _contactPersonCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _salaryCtrl = TextEditingController();
  final _amtCtrl = TextEditingController(text: '0');

  late String _type;
  String _empRole = 'Salesman';
  String? _avatarPath;
  bool _saving = false;

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 800,
      );
      if (picked != null && mounted) {
        setState(() => _avatarPath = picked.path);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('ছবি নেওয়া যায়নি')));
      }
    }
  }

  void _showPhotoPickerSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'প্রোফাইল ছবি যুক্ত করুন',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickPhoto(ImageSource.camera);
                    },
                    icon: const Icon(Icons.camera_alt_rounded),
                    label: const Text('ছবি তুলুন'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickPhoto(ImageSource.gallery);
                    },
                    icon: const Icon(Icons.photo_library_rounded),
                    label: const Text('গ্যালারি'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const List<String> _roles = [
    'Salesman',
    'Manager',
    'Store Keeper',
    'Accountant',
    'Delivery',
  ];

  @override
  void initState() {
    super.initState();
    _type = widget.existingEmployee != null
        ? 'employee'
        : (widget.existingParty?.type ?? widget.initialType);

    if (widget.existingParty != null) {
      final p = widget.existingParty!;
      _avatarPath = p.avatarPath;
      _addressCtrl.text = p.address ?? '';
      _amtCtrl.text = p.dueBalance.abs().toStringAsFixed(0);
      // Extract 11-digit phone if embedded in phone metadata
      final phoneMatch = RegExp(r'01\d{9}').firstMatch(p.phone);
      _phoneCtrl.text =
          phoneMatch?.group(0) ?? p.phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (_phoneCtrl.text.length > 11) {
        _phoneCtrl.text = _phoneCtrl.text.substring(0, 11);
      }

      if (p.type == 'supplier') {
        final parenMatch = RegExp(r'^(.*?)\s*\((.*?)\)$')
            .firstMatch(p.name.trim());
        if (parenMatch != null) {
          _companyCtrl.text = parenMatch.group(1)?.trim() ?? '';
          _nameCtrl.text = parenMatch.group(2)?.trim() ?? '';
        } else {
          _companyCtrl.text = p.name;
        }
        final repMatch = RegExp(r'প্রতিনিধি:\s*([^•]+)').firstMatch(p.phone);
        if (repMatch != null) {
          _contactPersonCtrl.text = repMatch.group(1)?.trim() ?? '';
        }
      } else {
        _nameCtrl.text = p.name;
      }
    } else if (widget.existingEmployee != null) {
      final s = widget.existingEmployee!;
      _nameCtrl.text = s.name;
      _avatarPath = s.avatarPath;
      if (_roles.contains(s.role)) {
        _empRole = s.role;
      }
      final phoneMatch = RegExp(r'01\d{9}').firstMatch(s.permissionsSummary);
      if (phoneMatch != null) _phoneCtrl.text = phoneMatch.group(0)!;
      final addrMatch = RegExp(r'ঠিকানা:\s*([^•]+)')
          .firstMatch(s.permissionsSummary);
      if (addrMatch != null) {
        _addressCtrl.text = addrMatch.group(1)?.trim() ?? '';
      }
      final salMatch = RegExp(r'স্যালারি:\s*৳?\s*([0-9০-৯,]+)')
          .firstMatch(s.permissionsSummary);
      if (salMatch != null) {
        const bn = '০১২৩৪৫৬৭৮৯';
        final rawSal = salMatch.group(1)!.replaceAll(',', '').split('').map((
          ch,
        ) {
          final i = bn.indexOf(ch);
          return i != -1 ? i.toString() : ch;
        }).join();
        _salaryCtrl.text = rawSal;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _companyCtrl.dispose();
    _contactPersonCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _salaryCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final rawName = _nameCtrl.text.trim();
    final company = _companyCtrl.text.trim();
    final contactPerson = _contactPersonCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final addr = _addressCtrl.text.trim();
    var ok = false;

    if (_type == 'employee') {
      final salaryVal = double.tryParse(_salaryCtrl.text.trim()) ?? 0;
      final metaParts = [
        'ফোন: $phone',
        if (addr.isNotEmpty) 'ঠিকানা: $addr',
        if (salaryVal > 0)
          'স্যালারি: ${PartnerFinanceService.formatTaka(salaryVal)}',
      ];
      if (widget.existingEmployee != null) {
        ok = await PartnerFinanceService.updateStaffMember(
          staffId: widget.existingEmployee!.id,
          name: rawName,
          role: _empRole,
          permissionsSummary: metaParts.join(' • '),
          avatarPath: _avatarPath,
          phone: phone,
          salary: salaryVal,
        );
      } else {
        ok = await PartnerFinanceService.addStaffMember(
          name: rawName,
          role: _empRole,
          permissionsSummary: metaParts.join(' • '),
          phone: phone,
          salary: salaryVal,
        );
      }
    } else if (_type == 'supplier') {
      final displayName = company.isNotEmpty && rawName.isNotEmpty
          ? '$company ($rawName)'
          : (company.isNotEmpty ? company : rawName);
      final dueVal = double.tryParse(_amtCtrl.text.trim()) ?? 0;
      if (widget.existingParty != null) {
        ok = await PartnerFinanceService.updateParty(
          partyId: widget.existingParty!.id,
          name: displayName,
          phone: phone,
          address: [
            addr,
            if (contactPerson.isNotEmpty) 'প্রতিনিধি: $contactPerson',
          ].where((e) => e.isNotEmpty).join(' • '),
          avatarPath: _avatarPath,
          dueBalance: -dueVal.abs(),
        );
      } else {
        ok = await PartnerFinanceService.addParty(
          type: 'supplier',
          name: displayName,
          phone: phone,
          address: [
            addr,
            if (contactPerson.isNotEmpty) 'প্রতিনিধি: $contactPerson',
          ].where((e) => e.isNotEmpty).join(' • '),
          avatarPath: _avatarPath,
          openingDue: dueVal,
        );
      }
    } else {
      final dueVal = double.tryParse(_amtCtrl.text.trim()) ?? 0;
      if (widget.existingParty != null) {
        ok = await PartnerFinanceService.updateParty(
          partyId: widget.existingParty!.id,
          name: rawName,
          phone: phone,
          address: addr.isNotEmpty ? addr : null,
          avatarPath: _avatarPath,
          dueBalance: dueVal.abs(),
        );
      } else {
        ok = await PartnerFinanceService.addParty(
          type: _type,
          name: rawName,
          phone: phone,
          address: addr.isNotEmpty ? addr : null,
          avatarPath: _avatarPath,
          openingDue: dueVal,
        );
      }
    }

    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return; // error already shown; do not pop as saved
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final surfaceBg = isDark
        ? const Color(0xFF0D1526)
        : const Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        title: Text(
          widget.isEditMode ? 'সদস্যের তথ্য এডিট করুন' : 'নতুন সদস্য যোগ করুন',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Centered Member Photo Picker (Customer / Supplier / Employee)
              Center(
                child: GestureDetector(
                  onTap: _showPhotoPickerSheet,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: PartnerTheme.primaryIndigo.withValues(
                          alpha: 0.12,
                        ),
                        backgroundImage: _avatarPath != null
                            ? FileImage(File(_avatarPath!))
                            : null,
                        child: _avatarPath == null
                            ? const Icon(
                                Icons.add_a_photo_rounded,
                                size: 30,
                                color: PartnerTheme.primaryIndigo,
                              )
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: PartnerTheme.primaryIndigo,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: _showPhotoPickerSheet,
                  child: Text(
                    _avatarPath != null
                        ? 'ছবি পরিবর্তন করুন'
                        : 'ছবি যুক্ত করুন (ঐচ্ছিক)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Member Type Dropdown (only for Business accounts when adding a new member)
              if (!widget.isEditMode && !AuthService.isPersonalAccount) ...[
                Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: DropdownButtonFormField<String>(
                    initialValue: _type,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'সদস্যের ধরন',
                      prefixIcon: Icon(Icons.groups_outlined, size: 18),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'customer',
                        child: Text('কাস্টমার'),
                      ),
                      DropdownMenuItem(
                        value: 'supplier',
                        child: Text('সাপ্লায়ার'),
                      ),
                      DropdownMenuItem(
                        value: 'employee',
                        child: Text('কর্মচারী'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _type = v);
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Identity & Contact Card
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    if (_type == 'supplier' && !AuthService.isPersonalAccount) ...[
                      TextFormField(
                        controller: _companyCtrl,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'প্রতিষ্ঠানের নাম *',
                          prefixIcon: Icon(
                            Icons.store_mall_directory_outlined,
                            size: 18,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        validator: (v) =>
                            (_type == 'supplier' &&
                                (v == null || v.trim().isEmpty) &&
                                _nameCtrl.text.trim().isEmpty)
                            ? 'প্রতিষ্ঠান বা সাপ্লায়ারের নাম দিন'
                            : null,
                      ),
                      Divider(height: 1, color: borderCol),
                    ],
                    TextFormField(
                      controller: _nameCtrl,
                      autofocus:
                          _type != 'supplier' || AuthService.isPersonalAccount,
                      decoration: InputDecoration(
                        labelText: (_type == 'supplier' &&
                                !AuthService.isPersonalAccount)
                            ? 'সাপ্লায়ারের নাম'
                            : 'নাম *',
                        prefixIcon: const Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      validator: (v) =>
                          ((_type != 'supplier' ||
                                  AuthService.isPersonalAccount) &&
                              (v == null || v.trim().isEmpty))
                          ? 'নাম লিখুন'
                          : null,
                    ),
                    Divider(height: 1, color: borderCol),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'মোবাইল নম্বর (১১ ডিজিট)',
                        prefixIcon: Icon(Icons.phone_outlined, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: borderCol),
                    TextFormField(
                      controller: _addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ঠিকানা',
                        prefixIcon: Icon(Icons.location_on_outlined, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Opening Due (for customer/supplier) OR Role Dropdown (for employee)
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: _type == 'employee'
                    ? Column(
                        children: [
                          TextFormField(
                            controller: _salaryCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'মাসিক স্যালারি (৳)',
                              prefixIcon: Icon(
                                Icons.payments_outlined,
                                size: 18,
                              ),
                              prefixText: '৳ ',
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                          ),
                          Divider(height: 1, color: borderCol),
                          DropdownButtonFormField<String>(
                            initialValue: _empRole,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'পদবী',
                              prefixIcon: Icon(Icons.badge_outlined, size: 18),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                            items: _roles
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(r),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _empRole = v);
                            },
                          ),
                        ],
                      )
                    : TextFormField(
                        controller: _amtCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'পূর্বের বাকি / জের (৳)',
                          prefixIcon: Icon(Icons.payments_outlined, size: 18),
                          prefixText: '৳ ',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 28),

              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded, size: 20),
                label: Text(
                  widget.isEditMode ? 'আপডেট' : 'সংরক্ষণ করুন',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryIndigo,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-Screen Employee Payment & Report Page (কর্মচারী বেতন ও পেমেন্ট হিস্ট্রি)
// ─────────────────────────────────────────────────────────────────────────────
class EmployeePaymentScreen extends StatefulWidget {
  final StaffMember employee;

  const EmployeePaymentScreen({super.key, required this.employee});

  @override
  State<EmployeePaymentScreen> createState() => _EmployeePaymentScreenState();
}

class _EmployeePaymentScreenState extends State<EmployeePaymentScreen> {
  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _accType = 'cash';
  String _paymentKind = 'salary'; // salary | advance
  String _periodMode = 'month'; // month | year (ONLY Month & Year)
  DateTime _anchor = DateTime.now();
  bool _showHistory = true;
  bool _saving = false;

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  @override
  void dispose() {
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _monthlySalary {
    final salMatch = RegExp(r'স্যালারি:\s*৳?\s*([0-9০-৯,]+)')
        .firstMatch(widget.employee.permissionsSummary);
    if (salMatch == null) return 0.0;
    const bn = '০১২৩৪৫৬৭৮৯';
    final raw = salMatch.group(1)!.replaceAll(',', '').split('').map((ch) {
      final i = bn.indexOf(ch);
      return i != -1 ? i.toString() : ch;
    }).join();
    return double.tryParse(raw) ?? 0.0;
  }

  String _bnYear(int year) {
    const en = '0123456789';
    const bn = '০১২৩৪৫৬৭৮৯';
    final s = year.toString();
    final buf = StringBuffer();
    for (final ch in s.split('')) {
      final idx = en.indexOf(ch);
      buf.write(idx == -1 ? ch : bn[idx]);
    }
    return buf.toString();
  }

  String get _periodLabel => _periodMode == 'month'
      ? '${_bnMonths[_anchor.month - 1]} ${_bnYear(_anchor.year)}'
      : '${_bnYear(_anchor.year)} সাল';

  String? _selectedPayAccountId;

  List<dynamic> get _matchingPayAccounts =>
      PartnerFinanceService.accounts.where((a) => a.type == _accType).toList();

  void _stepAnchor(int dir) {
    setState(() {
      if (_periodMode == 'month') {
        _anchor = DateTime(_anchor.year, _anchor.month + dir, 1);
      } else {
        _anchor = DateTime(_anchor.year + dir, 1, 1);
      }
    });
  }

  List<LedgerTransaction> get _employeePayments {
    final nameLow = widget.employee.name.toLowerCase();
    return PartnerFinanceService.transactions.where((t) {
      final nameMatch = t.customerName.toLowerCase().contains(nameLow) ||
          t.note.toLowerCase().contains(nameLow);
      if (!nameMatch) return false;
      if (_periodMode == 'month') {
        return t.timestamp.year == _anchor.year &&
            t.timestamp.month == _anchor.month;
      }
      return t.timestamp.year == _anchor.year;
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  Future<void> _exportEmployeeReport(
    List<LedgerTransaction> history,
    double totalSalary,
    double advanceAmt,
    double dueAmt,
    double totalPaid, {
    required bool isExcel,
  }) async {
    try {
      final title = '${widget.employee.name} — বেতন রিপোর্ট ($_periodLabel)';
      final headers = ['আইডি', 'ধরণ / বিবরণ', 'মাধ্যম', 'তারিখ', 'টাকা'];
      final rows = history
          .map((t) => [
                t.id,
                t.note.isEmpty ? t.customerName : t.note,
                PartnerFinanceService.accountTypeLabel(t.accountType),
                PartnerFinanceService.formatBnDateTime(t.timestamp),
                PartnerFinanceService.formatTaka(t.amount),
              ])
          .toList();
      final totals = [
        'মোট বেতন: ${PartnerFinanceService.formatTaka(totalSalary)}',
        'অগ্রিম: ${PartnerFinanceService.formatTaka(advanceAmt)}',
        'বকেয়া: ${PartnerFinanceService.formatTaka(dueAmt)}',
        'মোট পরিশোধিত: ${PartnerFinanceService.formatTaka(totalPaid)}',
      ];
      if (isExcel) {
        await ReportExport.shareExcel(
          title: title,
          headers: headers,
          rows: rows,
          totals: totals,
          filePrefix: 'employee-salary',
        );
      } else {
        await ReportExport.sharePdf(
          title: title,
          subtitle: '${widget.employee.role} • মোট এন্ট্রি: ${PartnerFinanceService.toBn(history.length)}টি',
          headers: headers,
          rows: rows,
          totals: totals,
          filePrefix: 'employee-salary',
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

  Future<void> _showSalaryVoucher({
    required double paidAmt,
    required bool isAdvance,
    required double periodSalary,
    required double totalPaidNow,
    required double dueNow,
    required String note,
  }) async {
    final now = DateTime.now();
    final voucherId = 'SAL-${now.millisecondsSinceEpoch.toString().substring(7)}';
    final dateStr = PartnerFinanceService.formatBnDateTime(now);
    final kindLabel = isAdvance ? 'অগ্রিম বেতন' : 'বেতন পরিশোধ';
    final shareText = [
      'লেনদেনটি রেকর্ড করা হয়েছে।',
      'ভাউচার আইডি: $voucherId',
      'তারিখ: $dateStr',
      'কর্মচারী: ${widget.employee.name} (${widget.employee.role})',
      '--------------------',
      'মোট বেতন ($_periodLabel): ${PartnerFinanceService.formatTaka(periodSalary)}',
      '$kindLabel: ${PartnerFinanceService.formatTaka(paidAmt)}',
      'মোট পরিশোধিত: ${PartnerFinanceService.formatTaka(totalPaidNow)}',
      'বকেয়া বেতন: ${PartnerFinanceService.formatTaka(dueNow)}',
      if (note.isNotEmpty) 'বিবরণ: $note',
    ].join('\n');

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryEmerald.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: PartnerTheme.primaryEmerald,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'বেতন ভাউচার',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'ID: $voucherId • $dateStr',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 16),
              Text(
                '${widget.employee.name} (${widget.employee.role})',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              _empVoucherRow('মোট বেতন ($_periodLabel)', PartnerFinanceService.formatTaka(periodSalary)),
              _empVoucherRow(kindLabel, PartnerFinanceService.formatTaka(paidAmt), color: PartnerTheme.primaryEmerald),
              _empVoucherRow('মোট পরিশোধিত', PartnerFinanceService.formatTaka(totalPaidNow)),
              _empVoucherRow('বকেয়া বেতন', PartnerFinanceService.formatTaka(dueNow), color: PartnerTheme.dangerRose, bold: true),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(text: shareText, subject: 'বেতন ভাউচার - ${widget.employee.name}'),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PartnerTheme.primaryEmerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text('শেয়ার করুন', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await ReportExport.sharePdf(
                          title: 'বেতন ভাউচার ($voucherId)',
                          subtitle: '${widget.employee.name} • $dateStr',
                          headers: ['বিবরণ', 'টাকা'],
                          rows: [
                            ['মোট বেতন ($_periodLabel)', PartnerFinanceService.formatTaka(periodSalary)],
                            [kindLabel, PartnerFinanceService.formatTaka(paidAmt)],
                            ['মোট পরিশোধিত', PartnerFinanceService.formatTaka(totalPaidNow)],
                            ['বকেয়া বেতন', PartnerFinanceService.formatTaka(dueNow)],
                          ],
                          filePrefix: 'salary-voucher-$voucherId',
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PartnerTheme.primaryBlue,
                        side: const BorderSide(color: PartnerTheme.primaryBlue),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                      label: const Text('PDF ভাউচার', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empVoucherRow(String label, String val, {Color? color, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.w600 : FontWeight.w600)),
          Text(
            val,
            style: TextStyle(
              fontSize: bold ? 14.5 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _payEmployee() async {
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (amt <= 0) return;

    setState(() => _saving = true);
    final note = _noteCtrl.text.trim();
    final isAdv = _paymentKind == 'advance';
    final ok = await PartnerFinanceService.addExpense(
      title: isAdv
          ? '${widget.employee.name} (অগ্রিম বেতন)'
          : '${widget.employee.name} (বেতন/পেমেন্ট)',
      amount: amt,
      accountType: _accType,
      accountId: (_accType == 'bank' || _accType == 'mfs')
          ? _selectedPayAccountId
          : null,
      note: note.isEmpty
          ? (isAdv
              ? 'কর্মচারী অগ্রিম বেতন: ${widget.employee.name}'
              : 'কর্মচারী বেতন/পেমেন্ট: ${widget.employee.name}')
          : (isAdv ? 'অগ্রিম: $note' : note),
    );

    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return;
    }
    _amtCtrl.clear();
    _noteCtrl.clear();
    setState(() => _saving = false);

    final periodSalary =
        _periodMode == 'year' ? _monthlySalary * 12 : _monthlySalary;
    final totalPaidNow = _employeePayments.fold(0.0, (s, t) => s + t.amount);
    final dueNow = periodSalary > 0
        ? (periodSalary - totalPaidNow).clamp(0.0, double.infinity)
        : 0.0;
    await _showSalaryVoucher(
      paidAmt: amt,
      isAdvance: isAdv,
      periodSalary: periodSalary,
      totalPaidNow: totalPaidNow,
      dueNow: dueNow,
      note: note,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final surfaceBg = isDark
        ? const Color(0xFF0D1526)
        : const Color(0xFFF5F7FB);

    final history = _employeePayments;
    final periodSalary =
        _periodMode == 'year' ? _monthlySalary * 12 : _monthlySalary;
    final totalPaid = history.fold(0.0, (s, t) => s + t.amount);
    final advancePaid = history
        .where((t) =>
            t.customerName.contains('অগ্রিম') || t.note.contains('অগ্রিম'))
        .fold(0.0, (s, t) => s + t.amount);
    final dueSalary = periodSalary > 0
        ? (periodSalary - totalPaid).clamp(0.0, double.infinity)
        : 0.0;
    final extraAdvance = periodSalary > 0 && totalPaid > periodSalary
        ? (totalPaid - periodSalary)
        : 0.0;
    final displayAdvance = advancePaid > 0 ? advancePaid : extraAdvance;
    final amtVal = double.tryParse(_amtCtrl.text.trim()) ?? 0;

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.employee.name,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              widget.employee.role,
              style: TextStyle(fontSize: 11, color: mutedCol),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
            onPressed: () => _exportEmployeeReport(
              history,
              periodSalary,
              displayAdvance,
              dueSalary,
              totalPaid,
              isExcel: false,
            ),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
            onPressed: () => _exportEmployeeReport(
              history,
              periodSalary,
              displayAdvance,
              dueSalary,
              totalPaid,
              isExcel: true,
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (v) async {
              if (v == 'edit') {
                final updated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddMemberScreen(
                      initialType: 'employee',
                      existingEmployee: widget.employee,
                    ),
                  ),
                );
                if (updated == true && mounted) setState(() {});
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18, color: PartnerTheme.primaryBlue),
                    SizedBox(width: 8),
                    Text('এডিট করুন', style: TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              children: [
                // Month & Year Filter ONLY (মাস | বছর + < > stepper)
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        decoration: BoxDecoration(
                          color: PartnerTheme.primaryBlue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _stepAnchor(-1),
                              icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 22),
                            ),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_periodMode == 'month') ...[
                                    DropdownButtonHideUnderline(
                                      child: DropdownButton<int>(
                                        value: _anchor.month,
                                        dropdownColor: PartnerTheme.primaryBlue,
                                        icon: const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: Colors.white70,
                                          size: 16,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        isDense: true,
                                        items: List.generate(
                                          12,
                                          (i) => DropdownMenuItem<int>(
                                            value: i + 1,
                                            child: Text(_bnMonths[i]),
                                          ),
                                        ),
                                        onChanged: (m) {
                                          if (m != null) {
                                            setState(() => _anchor = DateTime(_anchor.year, m, 1));
                                          }
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  DropdownButtonHideUnderline(
                                    child: DropdownButton<int>(
                                      value: _anchor.year,
                                      dropdownColor: PartnerTheme.primaryBlue,
                                      icon: const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: Colors.white70,
                                        size: 16,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      isDense: true,
                                      items: List.generate(7, (i) => DateTime.now().year - 4 + i)
                                          .map(
                                            (y) => DropdownMenuItem<int>(
                                              value: y,
                                              child: Text(_bnYear(y)),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (y) {
                                        if (y != null) {
                                          setState(() => _anchor = DateTime(y, _anchor.month, 1));
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _stepAnchor(1),
                              icon: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 22),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(
                        'মাস',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _periodMode == 'month' ? Colors.white : null,
                        ),
                      ),
                      selected: _periodMode == 'month',
                      selectedColor: PartnerTheme.primaryBlue,
                      onSelected: (_) => setState(() {
                        _periodMode = 'month';
                        _anchor = DateTime.now();
                      }),
                    ),
                    const SizedBox(width: 4),
                    ChoiceChip(
                      label: Text(
                        'বছর',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _periodMode == 'year' ? Colors.white : null,
                        ),
                      ),
                      selected: _periodMode == 'year',
                      selectedColor: PartnerTheme.primaryBlue,
                      onSelected: (_) => setState(() {
                        _periodMode = 'year';
                        _anchor = DateTime.now();
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Summary Strip: মোট বেতন | অগ্রিম | বকেয়া + মোট পরিশোধিত
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'মোট বেতন',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: mutedCol,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(periodSalary),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  'অগ্রিম',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: mutedCol,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(displayAdvance),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.warningAmber,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'বকেয়া',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: mutedCol,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(dueSalary),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.dangerRose,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 16, color: borderCol),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'মোট পরিশোধিত: ${PartnerFinanceService.formatTaka(totalPaid)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: PartnerTheme.primaryEmerald,
                            ),
                          ),
                          Text(
                            '${PartnerFinanceService.toBn(history.length)}টি পেমেন্ট',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Payment Entry Box (বেতন পরিশোধ | অগ্রিম বেতন)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(
                                child: Text(
                                  'বেতন পরিশোধ',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                              selected: _paymentKind == 'salary',
                              selectedColor: PartnerTheme.primaryBlue.withValues(alpha: 0.16),
                              onSelected: (_) => setState(() => _paymentKind = 'salary'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(
                                child: Text(
                                  'অগ্রিম বেতন',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                              selected: _paymentKind == 'advance',
                              selectedColor: PartnerTheme.warningAmber.withValues(alpha: 0.18),
                              onSelected: (_) => setState(() => _paymentKind = 'advance'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _amtCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'পরিমাণ (৳)',
                          prefixText: '৳ ',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _accType,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'মাধ্যম',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'cash',
                            child: Text(
                              'ক্যাশ',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'bank',
                            child: Text(
                              'ব্যাংক',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'mfs',
                            child: Text(
                              'বিকাশ / নগদ',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _accType = v;
                              final accs = _matchingPayAccounts;
                              _selectedPayAccountId = accs.isNotEmpty
                                  ? accs.first.id as String?
                                  : null;
                            });
                          }
                        },
                      ),
                      if (_accType == 'bank' || _accType == 'mfs') ...[
                        const SizedBox(height: 10),
                        Builder(
                          builder: (_) {
                            final accs = _matchingPayAccounts;
                            if (accs.isEmpty) {
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.brandOrange.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _accType == 'bank'
                                      ? 'কোনো ব্যাংক অ্যাকাউন্ট যুক্ত নেই — ব্যাংক ও MFS থেকে যুক্ত করুন'
                                      : 'কোনো মোবাইল ব্যাংকিং নাম্বার যুক্ত নেই — ব্যাংক ও MFS থেকে যুক্ত করুন',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: PartnerTheme.brandOrange,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            }
                            final curVal = accs.any((a) => a.id == _selectedPayAccountId)
                                ? _selectedPayAccountId
                                : accs.first.id as String;
                            return DropdownButtonFormField<String>(
                              key: ValueKey('emp_acc_${_accType}_$curVal'),
                              initialValue: curVal,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: _accType == 'bank'
                                    ? 'প্রতিষ্ঠানের ব্যাংক অ্যাকাউন্ট নির্বাচন করুন'
                                    : 'মোবাইল ব্যাংকিং নাম্বার নির্বাচন করুন',
                                prefixIcon: Icon(
                                  _accType == 'bank'
                                      ? Icons.account_balance_outlined
                                      : Icons.phone_android_rounded,
                                  size: 18,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                isDense: true,
                              ),
                              items: accs.map((a) {
                                final numStr = (a.accountNumber != null &&
                                        '${a.accountNumber}'.trim().isNotEmpty)
                                    ? ' (${a.accountNumber})'
                                    : '';
                                final balStr = PartnerFinanceService.formatTaka(
                                    (a.balance as double?) ?? 0);
                                return DropdownMenuItem<String>(
                                  value: a.id as String,
                                  child: Text(
                                    '${a.name}$numStr • $balStr',
                                    style: const TextStyle(fontSize: 12.5),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _selectedPayAccountId = v);
                                }
                              },
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: _noteCtrl,
                        decoration: InputDecoration(
                          labelText: 'নোট',
                          hintText: 'যেমন: ডিসেম্বর মাসের বেতন',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: (!_saving && amtVal > 0)
                              ? _payEmployee
                              : null,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text(
                            'পেমেন্ট নিশ্চিত করুন',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: PartnerTheme.primaryEmerald,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Employee Payment History (Hidden by default; shown on tapping রিপোর্ট)
          Expanded(
            child: !_showHistory
                ? Center(
                    child: TextButton.icon(
                      onPressed: () => setState(() => _showHistory = true),
                      icon: Icon(
                        Icons.assessment_outlined,
                        size: 18,
                        color: mutedCol,
                      ),
                      label: Text(
                        'পেমেন্ট হিস্ট্রি দেখতে উপরের রিপোর্টে ট্যাপ করুন',
                        style: TextStyle(
                          fontSize: 12,
                          color: mutedCol,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : history.isEmpty
                ? Center(
                    child: Text(
                      'এখনো কোনো পেমেন্ট করা হয়নি',
                      style: TextStyle(fontSize: 12.5, color: mutedCol),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final t = history[i];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 17,
                              backgroundColor: PartnerTheme.primaryEmerald
                                  .withValues(alpha: 0.14),
                              child: const Icon(
                                Icons.payments_outlined,
                                size: 16,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.note,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${PartnerFinanceService.formatBnDateTime(t.timestamp)} • ${PartnerFinanceService.accountTypeLabel(t.accountType)}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              PartnerFinanceService.formatTaka(t.amount),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.primaryEmerald,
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
