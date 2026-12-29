import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/withdraw_password_guard.dart';

class BusinessReferralDashboardScreen extends StatefulWidget {
  const BusinessReferralDashboardScreen({super.key});

  @override
  State<BusinessReferralDashboardScreen> createState() =>
      _BusinessReferralDashboardScreenState();
}

class _BusinessReferralDashboardScreenState
    extends State<BusinessReferralDashboardScreen> {
  static const String _storageKey = 'business_referral_dashboard_v1';

  int _tab = 0; // 0 = সব হিস্ট্রি, 1 = আয়, 2 = উত্তোলন, 3 = মেম্বার
  String _dateFilter = 'all'; // all, day, month, year, custom
  DateTimeRange? _customRange;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _incomes = [];
  List<Map<String, dynamic>> _withdrawals = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String _referralCode() {
    final acc = AuthService.cachedAccount;
    final parsedId = int.tryParse((acc?.id ?? '').trim());
    final seq = (parsedId != null && parsedId > 0) ? parsedId : 1;
    final digits = seq.toString().padLeft(4, '0');
    return 'PDM$digits';
  }

  Future<void> _loadData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _members = ((decoded['members'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _incomes = ((decoded['incomes'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _withdrawals = ((decoded['withdrawals'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _saveData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'members': _members,
          'incomes': _incomes,
          'withdrawals': _withdrawals,
        }),
      );
    } catch (_) {}
  }

  bool _matchesDate(String iso) {
    if (_dateFilter == 'all') return true;
    final dt = DateTime.tryParse(iso);
    if (dt == null) return true;
    final now = DateTime.now();
    if (_dateFilter == 'day') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }
    if (_dateFilter == 'month') {
      return dt.year == now.year && dt.month == now.month;
    }
    if (_dateFilter == 'year') {
      return dt.year == now.year;
    }
    if (_dateFilter == 'custom' && _customRange != null) {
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
      return !dt.isBefore(start) && !dt.isAfter(end);
    }
    return true;
  }

  List<Map<String, dynamic>> get _filteredMembers =>
      _members.where((e) => _matchesDate('${e['date'] ?? ''}')).toList();

  List<Map<String, dynamic>> get _filteredIncomes =>
      _incomes.where((e) => _matchesDate('${e['date'] ?? ''}')).toList();

  List<Map<String, dynamic>> get _filteredWithdrawals =>
      _withdrawals.where((e) => _matchesDate('${e['date'] ?? ''}')).toList();

  double get _totalIncome => _incomes.fold<double>(
    0,
    (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
  );

  double get _totalWithdrawn => _withdrawals.fold<double>(
    0,
    (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
  );

  double get _filteredTotalIncome => _filteredIncomes.fold<double>(
    0,
    (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
  );

  double get _filteredTotalWithdrawn => _filteredWithdrawals.fold<double>(
    0,
    (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
  );

  double get _availableBalance =>
      (_totalIncome - _totalWithdrawn).clamp(0.0, double.infinity);

  String _dateFilterLabel() {
    switch (_dateFilter) {
      case 'day':
        return 'আজ';
      case 'month':
        return 'এই মাস';
      case 'year':
        return 'এই বছর';
      case 'custom':
        if (_customRange != null) {
          return '${_formatDate(_customRange!.start.toIso8601String())} - ${_formatDate(_customRange!.end.toIso8601String())}';
        }
        return 'কাস্টম';
      default:
        return 'সকল সময়';
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange:
          _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _dateFilter = 'custom';
      });
    }
  }

  Future<void> _showExportSheet() async {
    final rows = <List<String>>[
      [
        'সারাংশ',
        'মোট রেফারেল/মেম্বার',
        '${PartnerFinanceService.toBn(_filteredMembers.length)} জন',
        _dateFilterLabel(),
      ],
      [
        'সারাংশ',
        'মোট আয়',
        PartnerFinanceService.formatTaka(_filteredTotalIncome),
        '',
      ],
      [
        'সারাংশ',
        'মোট উত্তোলন',
        PartnerFinanceService.formatTaka(_filteredTotalWithdrawn),
        '',
      ],
      [
        'সারাংশ',
        'বর্তমান ব্যালেন্স',
        PartnerFinanceService.formatTaka(_availableBalance),
        '',
      ],
      ..._combinedHistory.map((e) {
        final isIncome = e['kind'] == 'income';
        final amt = (e['amount'] as num?)?.toDouble() ?? 0;
        return [
          _formatDate('${e['date'] ?? ''}'),
          isIncome
              ? '${e['title'] ?? 'রেফারেল কমিশন'}'
              : 'উত্তোলন (${e['method'] ?? ''} • ${e['account'] ?? ''})',
          '${isIncome ? '+' : '-'}${PartnerFinanceService.formatTaka(amt)}',
          '${e['status'] ?? (isIncome ? 'জমা হয়েছে' : 'পেন্ডিং')}',
        ];
      }),
    ];

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'রেফারেল রিপোর্ট ডাউনলোড',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'সময়কাল: ${_dateFilterLabel()}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1AE11D48),
                  child: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Color(0xFFE11D48),
                  ),
                ),
                title: const Text(
                  'PDF ডাউনলোড করুন',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('প্রিন্ট ও শেয়ারের জন্য PDF ফাইল'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ReportExport.sharePdf(
                    title: 'রেফারেল ড্যাশবোর্ড রিপোর্ট',
                    subtitle:
                        '${PartnerFinanceService.activeOutletName} • ${_dateFilterLabel()}',
                    headers: const ['তারিখ', 'বিবরণ', 'পরিমাণ', 'স্ট্যাটাস'],
                    rows: rows,
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1A059669),
                  child: Icon(
                    Icons.table_chart_rounded,
                    color: PartnerTheme.primaryEmerald,
                  ),
                ),
                title: const Text(
                  'Excel (CSV) ডাউনলোড করুন',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Microsoft Excel / Google Sheets ফরম্যাট'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ReportExport.shareExcel(
                    title: 'রেফারেল ড্যাশবোর্ড রিপোর্ট',
                    subtitle:
                        '${PartnerFinanceService.activeOutletName} • ${_dateFilterLabel()}',
                    headers: const ['তারিখ', 'বিবরণ', 'পরিমাণ', 'স্ট্যাটাস'],
                    rows: rows,
                    filePrefix: 'referral-dashboard-report',
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso) ?? DateTime.now();
    return '${PartnerFinanceService.toBn(dt.day)}/${PartnerFinanceService.toBn(dt.month)}/${dt.year}';
  }

  Future<void> _openWithdrawPage() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _BusinessReferralWithdrawPage(
          availableBalance: _availableBalance,
        ),
      ),
    );
    if (result == null) return;
    _withdrawals.insert(0, result);
    await _saveData();
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('উত্তোলন রিকোয়েস্ট জমা হয়েছে (স্ট্যাটাস: পেন্ডিং)'),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
    }
  }

  List<Map<String, dynamic>> get _combinedHistory {
    final list = <Map<String, dynamic>>[];
    for (final i in _filteredIncomes) {
      list.add({
        ...i,
        'kind': 'income',
      });
    }
    for (final w in _filteredWithdrawals) {
      list.add({
        ...w,
        'kind': 'withdraw',
      });
    }
    list.sort(
      (a, b) => '${b['date'] ?? ''}'.compareTo('${a['date'] ?? ''}'),
    );
    return list;
  }

  void _openDetailPage({
    required String title,
    required String kind,
    required Color accentColor,
    required String summaryValue,
    required List<Map<String, dynamic>> items,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _BusinessReferralDetailPage(
          title: title,
          kind: kind,
          accentColor: accentColor,
          summaryValue: summaryValue,
          periodLabel: _dateFilterLabel(),
          items: items,
        ),
      ),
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

    final code = _referralCode();
    final link = 'https://priyodeal.com/register?ref=$code';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'রেফারেল আয়',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'ডাউনলোড (PDF / Excel)',
            icon: const Icon(Icons.download_rounded),
            onPressed: _showExportSheet,
          ),
          IconButton(
            tooltip: 'রেফারেল লিংক শেয়ার',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => SharePlus.instance.share(
              ShareParams(
                text:
                    'প্রিয়ডিল অ্যাপে অ্যাকাউন্ট খুলুন আমার রেফারেল কোড ব্যবহার করে!\nরেফারেল কোড: $code\nলিংক: $link',
                subject: 'প্রিয়ডিল রেফারেল ($code)',
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 0. Top Date Filter Bar (সব | দিন | মাস | বছর | কাস্টম)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            size: 16,
                            color: PartnerTheme.primaryBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'তারিখ ফিল্টার: ${_dateFilterLabel()}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: mutedCol,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final f in const [
                              ('all', 'সব'),
                              ('day', 'দিন'),
                              ('month', 'মাস'),
                              ('year', 'বছর'),
                              ('custom', 'কাস্টম'),
                            ]) ...[
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    f.$2,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  selected: _dateFilter == f.$1,
                                  onSelected: (_) {
                                    if (f.$1 == 'custom') {
                                      _pickCustomRange();
                                    } else {
                                      setState(() => _dateFilter = f.$1);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 1. Main Reward Points & Referral Balance Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x220A3D7A),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Reward Points Summary Banner (Customer: 10 pts, Reseller: 20 pts — Admin configurable)
                      Builder(
                        builder: (_) {
                          final totalPts = _filteredMembers.fold<int>(
                            0,
                            (s, m) =>
                                s +
                                ((m['points'] as num?)?.toInt() ??
                                    (m['role'] == 'reseller' ? 20 : 10)),
                          );
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.stars_rounded,
                                  color: Color(0xFFFDE047),
                                  size: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'মোট রিওয়ার্ড পয়েন্ট: ${PartnerFinanceService.toBn(totalPts)} পয়েন্ট',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'কাস্টমার রেফার: +১০ পয়েন্ট • ব্যবসায়িক রিসেলার: +২০ পয়েন্ট (অ্যাডমিন থেকে পরিবর্তনযোগ্য)',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.card_giftcard_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'বর্তমান রেফারেল ব্যালেন্স',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _openWithdrawPage,
                            icon: const Icon(
                              Icons.arrow_upward_rounded,
                              size: 15,
                            ),
                            label: const Text(
                              'উত্তোলন',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF0A3D7A),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        PartnerFinanceService.formatTaka(_availableBalance),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'আপনার রেফারেল কোড',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                  Text(
                                    code,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'কপি করুন',
                              icon: const Icon(
                                Icons.copy_rounded,
                                color: Colors.white,
                                size: 19,
                              ),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: link));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'রেফারেল লিংক কপি হয়েছে ($code)',
                                    ),
                                    backgroundColor: PartnerTheme.primaryBlue,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. 4-Metric Dashboard Grid (Each card opens its own detail page)
                Row(
                  children: [
                    Expanded(
                      child: _statCard(
                        cardBg: cardBg,
                        borderCol: borderCol,
                        mutedCol: mutedCol,
                        icon: Icons.group_add_rounded,
                        color: PartnerTheme.primaryIndigo,
                        label: 'মোট রেফারেল',
                        value:
                            '${PartnerFinanceService.toBn(_filteredMembers.length)} জন',
                        onTap: () => _openDetailPage(
                          title: 'মোট রেফারেল তালিকা',
                          kind: 'referrals',
                          accentColor: PartnerTheme.primaryIndigo,
                          summaryValue:
                              '${PartnerFinanceService.toBn(_filteredMembers.length)} জন',
                          items: _filteredMembers,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _statCard(
                        cardBg: cardBg,
                        borderCol: borderCol,
                        mutedCol: mutedCol,
                        icon: Icons.people_alt_rounded,
                        color: PartnerTheme.primaryBlue,
                        label: 'মোট মেম্বার',
                        value:
                            '${PartnerFinanceService.toBn(_filteredMembers.length)} জন',
                        onTap: () => _openDetailPage(
                          title: 'মোট মেম্বার তালিকা',
                          kind: 'members',
                          accentColor: PartnerTheme.primaryBlue,
                          summaryValue:
                              '${PartnerFinanceService.toBn(_filteredMembers.length)} জন',
                          items: _filteredMembers,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _statCard(
                        cardBg: cardBg,
                        borderCol: borderCol,
                        mutedCol: mutedCol,
                        icon: Icons.trending_up_rounded,
                        color: PartnerTheme.primaryEmerald,
                        label: 'মোট আয়',
                        value: PartnerFinanceService.formatTaka(
                          _filteredTotalIncome,
                        ),
                        onTap: () => _openDetailPage(
                          title: 'মোট আয় বিবরণ',
                          kind: 'income',
                          accentColor: PartnerTheme.primaryEmerald,
                          summaryValue: PartnerFinanceService.formatTaka(
                            _filteredTotalIncome,
                          ),
                          items: _filteredIncomes,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _statCard(
                        cardBg: cardBg,
                        borderCol: borderCol,
                        mutedCol: mutedCol,
                        icon: Icons.account_balance_wallet_outlined,
                        color: const Color(0xFFEA580C),
                        label: 'মোট উত্তোলন',
                        value: PartnerFinanceService.formatTaka(
                          _filteredTotalWithdrawn,
                        ),
                        onTap: () => _openDetailPage(
                          title: 'মোট উত্তোলন বিবরণ',
                          kind: 'withdraw',
                          accentColor: const Color(0xFFEA580C),
                          summaryValue: PartnerFinanceService.formatTaka(
                            _filteredTotalWithdrawn,
                          ),
                          items: _filteredWithdrawals,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 3. History Header & Filter Tabs
                const Text(
                  'রেফারেল হিস্ট্রি',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final t in const [
                        (0, 'সব'),
                        (1, 'আয়'),
                        (2, 'উত্তোলন'),
                        (3, 'মেম্বার'),
                      ]) ...[
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              t.$2,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            selected: _tab == t.$1,
                            onSelected: (_) => setState(() => _tab = t.$1),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // 4. History List Content
                if (_tab == 3)
                  _buildMembersList(cardBg, borderCol, mutedCol)
                else
                  _buildTransactionsList(cardBg, borderCol, mutedCol),
              ],
            ),
    );
  }

  Widget _statCard({
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: color),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: mutedCol),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: mutedCol,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMembersList(Color cardBg, Color borderCol, Color mutedCol) {
    final members = _filteredMembers;
    if (members.isEmpty) {
      return _emptyHistoryBox(
        cardBg,
        borderCol,
        mutedCol,
        Icons.groups_2_outlined,
        'এখনো কোনো রেফার্ড মেম্বার যুক্ত হয়নি',
        'আপনার রেফারেল লিংক শেয়ার করলে নতুন মেম্বারদের তালিকা এখানে দেখা যাবে।',
      );
    }
    return Column(
      children: members.map((m) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: PartnerTheme.primaryIndigo.withValues(
                  alpha: 0.12,
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: PartnerTheme.primaryIndigo,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${m['name'] ?? 'সদস্য'}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${m['phone'] ?? ''} • ${_formatDate('${m['date'] ?? ''}')}',
                      style: TextStyle(fontSize: 11, color: mutedCol),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: PartnerTheme.primaryEmerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'সক্রিয়',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: PartnerTheme.primaryEmerald,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTransactionsList(Color cardBg, Color borderCol, Color mutedCol) {
    final items = _tab == 0
        ? _combinedHistory
        : _tab == 1
        ? _combinedHistory.where((e) => e['kind'] == 'income').toList()
        : _combinedHistory.where((e) => e['kind'] == 'withdraw').toList();

    if (items.isEmpty) {
      return _emptyHistoryBox(
        cardBg,
        borderCol,
        mutedCol,
        Icons.history_rounded,
        _tab == 1
            ? 'কোনো রেফারেল আয়ের হিস্ট্রি নেই'
            : _tab == 2
            ? 'কোনো উত্তোলনের হিস্ট্রি নেই'
            : 'এখনো কোনো রেফারেল হিস্ট্রি নেই',
        'রেফারেল থেকে আয় এবং উত্তোলনের সমস্ত বিবরণ এখানে জমা থাকবে।',
      );
    }

    return Column(
      children: items.map((e) {
        final isIncome = e['kind'] == 'income';
        final amt = (e['amount'] as num?)?.toDouble() ?? 0;
        final status = '${e['status'] ?? (isIncome ? 'জমা হয়েছে' : 'পেন্ডিং')}';
        final isCompleted = status == 'সম্পন্ন' || status == 'জমা হয়েছে';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor:
                    (isIncome
                            ? PartnerTheme.primaryEmerald
                            : const Color(0xFFEA580C))
                        .withValues(alpha: 0.12),
                child: Icon(
                  isIncome
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded,
                  color: isIncome
                      ? PartnerTheme.primaryEmerald
                      : const Color(0xFFEA580C),
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isIncome
                          ? '${e['title'] ?? 'রেফারেল কমিশন'}'
                          : 'উত্তোলন (${e['method'] ?? ''} • ${e['account'] ?? ''})',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate('${e['date'] ?? ''}'),
                      style: TextStyle(fontSize: 11, color: mutedCol),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isIncome ? '+' : '-'}${PartnerFinanceService.formatTaka(amt)}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isIncome
                          ? PartnerTheme.primaryEmerald
                          : const Color(0xFFEA580C),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (isCompleted
                                  ? PartnerTheme.primaryEmerald
                                  : const Color(0xFFEA580C))
                              .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: isCompleted
                            ? PartnerTheme.primaryEmerald
                            : const Color(0xFFEA580C),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyHistoryBox(
    Color cardBg,
    Color borderCol,
    Color mutedCol,
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        children: [
          Icon(icon, size: 38, color: mutedCol.withValues(alpha: 0.45)),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: mutedCol),
          ),
        ],
      ),
    );
  }
}

class _BusinessReferralWithdrawPage extends StatefulWidget {
  final double availableBalance;

  const _BusinessReferralWithdrawPage({required this.availableBalance});

  @override
  State<_BusinessReferralWithdrawPage> createState() =>
      _BusinessReferralWithdrawPageState();
}

class _BusinessReferralWithdrawPageState
    extends State<_BusinessReferralWithdrawPage> {
  String _method = 'বিকাশ মার্চেন্ট';
  final TextEditingController _numberCtrl = TextEditingController();
  final TextEditingController _bankNameCtrl = TextEditingController();
  final TextEditingController _holderCtrl = TextEditingController();
  late final TextEditingController _amtCtrl;
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _amtCtrl = TextEditingController(
      text: widget.availableBalance > 0
          ? widget.availableBalance.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _bankNameCtrl.dispose();
    _holderCtrl.dispose();
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amtCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final accNum = _numberCtrl.text.trim();
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সঠিক টাকার পরিমাণ লিখুন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    if (amt > widget.availableBalance) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('পর্যাপ্ত রেফারেল ব্যালেন্স নেই'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    if (accNum.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _method == 'ব্যাংক অ্যাকাউন্ট'
                ? 'ব্যাংক অ্যাকাউন্ট নাম্বার লিখুন'
                : '$_method নাম্বার লিখুন',
          ),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    if (_method != 'ব্যাংক অ্যাকাউন্ট') {
      final mobileErr = validateMobileBankingNumber(accNum);
      if (mobileErr != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(mobileErr),
            backgroundColor: PartnerTheme.dangerRose,
          ),
        );
        return;
      }
    }
    final verified = await verifyWithdrawalPassword(context);
    if (!verified || !mounted) return;
    final now = DateTime.now();
    final isBank = _method == 'ব্যাংক অ্যাকাউন্ট';
    final displayAcc = isBank && _bankNameCtrl.text.trim().isNotEmpty
        ? '${_bankNameCtrl.text.trim()} • $accNum'
        : accNum;
    Navigator.of(context).pop(<String, dynamic>{
      'id': 'WD-${now.millisecondsSinceEpoch.toString().substring(7)}',
      'amount': amt,
      'method': _method,
      'account': displayAcc,
      'bankName': _bankNameCtrl.text.trim(),
      'holderName': _holderCtrl.text.trim(),
      'note': _noteCtrl.text.trim(),
      'status': 'পেন্ডিং',
      'date': now.toIso8601String(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final isBank = _method == 'ব্যাংক অ্যাকাউন্ট';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'টাকা উত্তোলন (উইথড্র)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A3D7A), Color(0xFF0057FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'উত্তোলনযোগ্য রেফারেল ব্যালেন্স',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    PartnerFinanceService.formatTaka(widget.availableBalance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'গ্রহণের মাধ্যম নির্বাচন করুন',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (label, icon) in const [
                  ('বিকাশ মার্চেন্ট', Icons.phone_android_rounded),
                  ('নগদ মার্চেন্ট', Icons.account_balance_wallet_outlined),
                  ('ব্যাংক অ্যাকাউন্ট', Icons.account_balance_outlined),
                ]) ...[
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _method = label),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _method == label
                              ? PartnerTheme.primaryBlue
                              : cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _method == label
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              icon,
                              size: 18,
                              color: _method == label
                                  ? Colors.white
                                  : PartnerTheme.primaryBlue,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: _method == label ? Colors.white : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (label != 'ব্যাংক অ্যাকাউন্ট') const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 16),

            if (isBank) ...[
              TextField(
                controller: _bankNameCtrl,
                decoration: InputDecoration(
                  labelText: 'ব্যাংকের নাম (যেমন: ডাচ-বাংলা, ইসলামী ব্যাংক)',
                  prefixIcon: const Icon(
                    Icons.account_balance_outlined,
                    size: 19,
                  ),
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _holderCtrl,
                decoration: InputDecoration(
                  labelText: 'অ্যাকাউন্ট হোল্ডারের নাম',
                  prefixIcon: const Icon(
                    Icons.person_outline_rounded,
                    size: 19,
                  ),
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            TextField(
              controller: _numberCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: isBank
                    ? 'ব্যাংক অ্যাকাউন্ট নাম্বার'
                    : '$_method নাম্বার',
                hintText: isBank ? 'অ্যাকাউন্ট নাম্বার লিখুন' : '01XXXXXXXXX',
                prefixIcon: Icon(
                  isBank
                      ? Icons.numbers_rounded
                      : Icons.phone_android_rounded,
                  size: 19,
                ),
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                labelText: 'উত্তোলনের পরিমাণ (৳)',
                prefixText: '৳ ',
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'নোট (ঐচ্ছিক)',
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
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
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                label: const Text(
                  'উত্তোলন রিকোয়েস্ট নিশ্চিত করুন',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessReferralDetailPage extends StatefulWidget {
  final String title;
  final String kind; // referrals, members, income, withdraw
  final Color accentColor;
  final String summaryValue;
  final String periodLabel;
  final List<Map<String, dynamic>> items;

  const _BusinessReferralDetailPage({
    required this.title,
    required this.kind,
    required this.accentColor,
    required this.summaryValue,
    required this.periodLabel,
    required this.items,
  });

  @override
  State<_BusinessReferralDetailPage> createState() =>
      _BusinessReferralDetailPageState();
}

class _BusinessReferralDetailPageState
    extends State<_BusinessReferralDetailPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso) ?? DateTime.now();
    return '${PartnerFinanceService.toBn(dt.day)}/${PartnerFinanceService.toBn(dt.month)}/${dt.year}';
  }

  Future<void> _exportDetail(List<Map<String, dynamic>> filtered) async {
    final isPeople = widget.kind == 'referrals' || widget.kind == 'members';
    final headers = isPeople
        ? const ['তারিখ', 'নাম', 'মোবাইল', 'স্ট্যাটাস']
        : const ['তারিখ', 'বিবরণ', 'পরিমাণ', 'স্ট্যাটাস'];
    final rows = filtered.map((e) {
      if (isPeople) {
        return [
          _formatDate('${e['date'] ?? ''}'),
          '${e['name'] ?? 'সদস্য'}',
          '${e['phone'] ?? ''}',
          'সক্রিয়',
        ];
      }
      final isIncome = widget.kind == 'income';
      final amt = (e['amount'] as num?)?.toDouble() ?? 0;
      return [
        _formatDate('${e['date'] ?? ''}'),
        isIncome
            ? '${e['title'] ?? 'রেফারেল কমিশন'}'
            : '${e['method'] ?? ''} • ${e['account'] ?? ''}',
        PartnerFinanceService.formatTaka(amt),
        '${e['status'] ?? (isIncome ? 'জমা হয়েছে' : 'পেন্ডিং')}',
      ];
    }).toList();

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.title} ডাউনলোড',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1AE11D48),
                  child: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Color(0xFFE11D48),
                  ),
                ),
                title: const Text(
                  'PDF ডাউনলোড করুন',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ReportExport.sharePdf(
                    title: widget.title,
                    subtitle:
                        '${PartnerFinanceService.activeOutletName} • ${widget.periodLabel}',
                    headers: headers,
                    rows: rows,
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1A059669),
                  child: Icon(
                    Icons.table_chart_rounded,
                    color: PartnerTheme.primaryEmerald,
                  ),
                ),
                title: const Text(
                  'Excel (CSV) ডাউনলোড করুন',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ReportExport.shareExcel(
                    title: widget.title,
                    subtitle:
                        '${PartnerFinanceService.activeOutletName} • ${widget.periodLabel}',
                    headers: headers,
                    rows: rows,
                    filePrefix: 'referral-${widget.kind}-report',
                  );
                },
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
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final isPeople = widget.kind == 'referrals' || widget.kind == 'members';
    final isIncome = widget.kind == 'income';

    final q = _query.trim().toLowerCase();
    final filtered = widget.items.where((e) {
      if (q.isEmpty) return true;
      return e.values.any((v) => '$v'.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'ডাউনলোড (PDF / Excel)',
            icon: const Icon(Icons.download_rounded),
            onPressed: () => _exportDetail(filtered),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: widget.accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: widget.accentColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: mutedCol,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.summaryValue,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: widget.accentColor,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: borderCol),
                        ),
                        child: Text(
                          widget.periodLabel,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'খুঁজুন...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    filled: true,
                    fillColor: cardBg,
                    isDense: true,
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
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isPeople
                                ? Icons.groups_2_outlined
                                : Icons.receipt_long_outlined,
                            size: 42,
                            color: mutedCol.withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'এই সময়কালে কোনো তথ্য পাওয়া যায়নি',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: mutedCol,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final e = filtered[i];
                      if (isPeople) {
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
                                radius: 20,
                                backgroundColor: widget.accentColor.withValues(
                                  alpha: 0.12,
                                ),
                                child: Icon(
                                  Icons.person_outline_rounded,
                                  color: widget.accentColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${e['name'] ?? 'সদস্য'}',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${e['phone'] ?? ''} • ${_formatDate('${e['date'] ?? ''}')}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: mutedCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.primaryEmerald.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'সক্রিয়',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      final amt = (e['amount'] as num?)?.toDouble() ?? 0;
                      final status =
                          '${e['status'] ?? (isIncome ? 'জমা হয়েছে' : 'পেন্ডিং')}';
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
                              radius: 20,
                              backgroundColor: widget.accentColor.withValues(
                                alpha: 0.12,
                              ),
                              child: Icon(
                                isIncome
                                    ? Icons.arrow_downward_rounded
                                    : Icons.arrow_upward_rounded,
                                color: widget.accentColor,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isIncome
                                        ? '${e['title'] ?? 'রেফারেল কমিশন'}'
                                        : 'উত্তোলন (${e['method'] ?? ''} • ${e['account'] ?? ''})',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatDate('${e['date'] ?? ''}'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${isIncome ? '+' : '-'}${PartnerFinanceService.formatTaka(amt)}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: widget.accentColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  status,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: mutedCol,
                                  ),
                                ),
                              ],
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
