import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

/// Dedicated Business SMS Dashboard ("এসএমএস") accessible from Business Home Screen.
/// Shows remaining SMS, total purchased SMS, total used SMS, SMS pack purchase flow,
/// and purchase/usage history.
class SmsDashboardScreen extends StatefulWidget {
  const SmsDashboardScreen({super.key});

  @override
  State<SmsDashboardScreen> createState() => _SmsDashboardScreenState();
}

class _SmsDashboardScreenState extends State<SmsDashboardScreen> {
  static const String _storageKey = 'business_sms_dashboard_v1';

  int _purchasedSms = 0;
  int _usedSms = 0;
  int _tab = 0; // 0 = সব, 1 = ক্রয়, 2 = ব্যবহৃত
  List<Map<String, dynamic>> _history = [];
  bool _loading = true;

  static const List<({String title, int smsCount, double price, String tag})>
      _packages = [
    (title: 'স্টার্টার প্যাক', smsCount: 100, price: 50, tag: 'ছোট দোকান'),
    (title: 'বিজনেস প্যাক', smsCount: 500, price: 200, tag: 'জনপ্রিয়'),
    (title: 'প্রো প্যাক', smsCount: 1000, price: 350, tag: 'সেরা সাশ্রয়'),
    (title: 'মেগা প্যাক', smsCount: 5000, price: 1500, tag: 'বড় ব্যবসা'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _purchasedSms = (map['purchased'] as num?)?.toInt() ?? 0;
        _usedSms = (map['used'] as num?)?.toInt() ?? 0;
        _history = ((map['history'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'purchased': _purchasedSms,
          'used': _usedSms,
          'history': _history,
        }),
      );
    } catch (_) {}
  }

  int get _remainingSms => (_purchasedSms - _usedSms).clamp(0, 999999999);

  String _fmtDate(String iso) {
    final dt = DateTime.tryParse(iso) ?? DateTime.now();
    return '${PartnerFinanceService.toBn(dt.day)}/${PartnerFinanceService.toBn(dt.month)}/${dt.year}';
  }

  Future<void> _buyPackage(
    ({String title, int smsCount, double price, String tag}) pkg,
  ) async {
    String method = 'বিকাশ';
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'এসএমএস প্যাক কিনুন',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx, false),
                    ),
                  ],
                ),
                Container(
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
                          Text(
                            pkg.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${PartnerFinanceService.toBn(pkg.smsCount)}টি এসএমএস',
                            style: const TextStyle(
                              fontSize: 12,
                              color: PartnerTheme.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        PartnerFinanceService.formatTaka(pkg.price),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'পেমেন্ট মাধ্যম নির্বাচন করুন',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in const ['বিকাশ', 'নগদ', 'রকেট', 'ব্যাংক'])
                      ChoiceChip(
                        label: Text(
                          m,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: method == m ? Colors.white : null,
                          ),
                        ),
                        selected: method == m,
                        selectedColor: PartnerTheme.primaryBlue,
                        onSelected: (_) => setS(() => method = m),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.shopping_cart_checkout_rounded, size: 18),
                  label: Text(
                    '${PartnerFinanceService.formatTaka(pkg.price)} দিয়ে ক্রয় নিশ্চিত করুন',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PartnerTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true) return;
    _purchasedSms += pkg.smsCount;
    _history.insert(0, {
      'id': 'SMS-${DateTime.now().millisecondsSinceEpoch}',
      'kind': 'buy',
      'title': '${pkg.title} (${PartnerFinanceService.toBn(pkg.smsCount)}টি)',
      'count': pkg.smsCount,
      'price': pkg.price,
      'method': method,
      'date': DateTime.now().toIso8601String(),
    });
    await _save();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${PartnerFinanceService.toBn(pkg.smsCount)}টি এসএমএস সফলভাবে যুক্ত হয়েছে ✓',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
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

    final filteredHistory = _history.where((e) {
      if (_tab == 1) return e['kind'] == 'buy';
      if (_tab == 2) return e['kind'] == 'used';
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'এসএমএস ড্যাশবোর্ড',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 1. Remaining SMS Hero Card
                Container(
                  padding: const EdgeInsets.all(18),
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
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.sms_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'অবশিষ্ট এসএমএস ব্যালেন্স',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            PartnerFinanceService.toBn(_remainingSms),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'টি এসএমএস',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Purchased vs Used Stats Row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.shopping_bag_outlined,
                              size: 18,
                              color: PartnerTheme.primaryEmerald,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'মোট কেনা এসএমএস',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: mutedCol,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${PartnerFinanceService.toBn(_purchasedSms)} টি',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.send_outlined,
                              size: 18,
                              color: Color(0xFFEA580C),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'মোট খরচ হয়েছে',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: mutedCol,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${PartnerFinanceService.toBn(_usedSms)} টি',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFEA580C),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 3. Buy New SMS Packages
                const Text(
                  'নতুন এসএমএস প্যাক কিনুন',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.25,
                  ),
                  itemCount: _packages.length,
                  itemBuilder: (_, i) {
                    final pkg = _packages[i];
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  pkg.title,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.primaryBlue
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  pkg.tag,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${PartnerFinanceService.toBn(pkg.smsCount)} এসএমএস',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: PartnerTheme.primaryBlue,
                                ),
                              ),
                              Text(
                                PartnerFinanceService.formatTaka(pkg.price),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: mutedCol,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(
                            width: double.infinity,
                            height: 32,
                            child: ElevatedButton(
                              onPressed: () => _buyPackage(pkg),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0C2E6B),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                elevation: 0,
                              ),
                              child: const Text(
                                'কিনুন',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),

                // 4. SMS History
                const Text(
                  'এসএমএস হিস্ট্রি',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final t in const [(0, 'সব'), (1, 'ক্রয়'), (2, 'ব্যবহৃত')])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            t.$2,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _tab == t.$1,
                          onSelected: (_) => setState(() => _tab = t.$1),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (filteredHistory.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 24,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderCol),
                    ),
                    child: Text(
                      'এখনো কোনো এসএমএস ক্রয় বা ব্যবহারের হিস্ট্রি নেই।',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: mutedCol),
                    ),
                  )
                else
                  ...filteredHistory.map((e) {
                    final isBuy = e['kind'] == 'buy';
                    final count = (e['count'] as num?)?.toInt() ?? 0;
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
                            radius: 18,
                            backgroundColor:
                                (isBuy
                                        ? PartnerTheme.primaryEmerald
                                        : const Color(0xFFEA580C))
                                    .withValues(alpha: 0.12),
                            child: Icon(
                              isBuy ? Icons.add_rounded : Icons.send_rounded,
                              size: 18,
                              color: isBuy
                                  ? PartnerTheme.primaryEmerald
                                  : const Color(0xFFEA580C),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${e['title'] ?? 'এসএমএস'}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${_fmtDate('${e['date'] ?? ''}')}${e['method'] != null ? ' • ${e['method']}' : ''}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: mutedCol,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${isBuy ? '+' : '-'}${PartnerFinanceService.toBn(count)} SMS',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isBuy
                                  ? PartnerTheme.primaryEmerald
                                  : const Color(0xFFEA580C),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
