import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

/// Dedicated Reward Points screen accessible from Profile.
/// Displays total reward points, admin-configurable earning rules
/// (Customer referral: 10 pts, Business/Reseller referral: 20 pts),
/// and reward points history.
class RewardPointsScreen extends StatefulWidget {
  const RewardPointsScreen({super.key});

  @override
  State<RewardPointsScreen> createState() => _RewardPointsScreenState();
}

class _RewardPointsScreenState extends State<RewardPointsScreen> {
  static const String _storageKey = 'reward_points_data_v1';

  int _customerRefPts = 10;
  int _resellerRefPts = 20;
  String _filter = 'all'; // all, customer, reseller
  List<Map<String, dynamic>> _history = [];
  bool _loading = true;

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
        _customerRefPts = (map['customerPoints'] as num?)?.toInt() ?? 10;
        _resellerRefPts = (map['resellerPoints'] as num?)?.toInt() ?? 20;
        _history = ((map['history'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  int get _totalPoints => _history.fold<int>(
    0,
    (sum, e) => sum + ((e['points'] as num?)?.toInt() ?? 0),
  );

  int get _customerRefCount =>
      _history.where((e) => e['type'] == 'customer').length;

  int get _resellerRefCount =>
      _history.where((e) => e['type'] == 'reseller').length;

  String _fmtDate(String iso) {
    final dt = DateTime.tryParse(iso) ?? DateTime.now();
    return '${PartnerFinanceService.toBn(dt.day)}/${PartnerFinanceService.toBn(dt.month)}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final filtered = _history.where((e) {
      if (_filter == 'all') return true;
      return e['type'] == _filter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'রিওয়ার্ড পয়েন্ট',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 1. Total Reward Points Hero Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4F46E5), Color(0xFF0A3D7A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x264F46E5),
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
                              Icons.stars_rounded,
                              color: Color(0xFFFDE047),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'মোট রিওয়ার্ড পয়েন্ট',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFDE047)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFFFDE047)
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              _totalPoints >= 5000
                                  ? 'গোল্ড পার্টনার • ৩য় জেন'
                                  : _totalPoints >= 1000
                                      ? 'সিলভার লিডার • ২য় জেন'
                                      : 'স্টার্টার মেম্বার • ১ম জেন',
                              style: const TextStyle(
                                color: Color(0xFFFEF08A),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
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
                            PartnerFinanceService.toBn(_totalPoints),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'পয়েন্ট',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'কাস্টমার রেফার: ${PartnerFinanceService.toBn(_customerRefCount)} জন',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 16,
                              color: Colors.white24,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            Expanded(
                              child: Text(
                                'রিসেলার রেফার: ${PartnerFinanceService.toBn(_resellerRefCount)} জন',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 1B. Rank Promotion & Generation Income Milestones (1,000 & 5,000 pts)
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 20,
                            color: Color(0xFFD97706),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'পদোন্নতি ও জেনারেশন আয় আপগ্রেড',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final tier in [
                        (
                          target: 1000,
                          rank: 'সিলভার লিডার (পদোন্নতি)',
                          benefit:
                              '১,০০০ রিওয়ার্ড পয়েন্ট পূর্ণ হলে প্রোফাইল আপগ্রেড হবে এবং ২য় জেনারেশনের আয় পাবেন।',
                          color: PartnerTheme.primaryBlue,
                        ),
                        (
                          target: 5000,
                          rank: 'গোল্ড পার্টনার (উচ্চতর পদবী)',
                          benefit:
                              '৫,০০০ রিওয়ার্ড পয়েন্ট পূর্ণ হলে পদবী আপডেট হবে এবং ৩য় জেনারেশনের আয় পাবেন।',
                          color: const Color(0xFFD97706),
                        ),
                      ]) ...[
                        Builder(
                          builder: (_) {
                            final unlocked = _totalPoints >= tier.target;
                            final progress =
                                (_totalPoints / tier.target).clamp(0.0, 1.0);
                            final remaining =
                                (tier.target - _totalPoints).clamp(0, tier.target);
                            return Container(
                              margin: EdgeInsets.only(
                                bottom: tier.target == 1000 ? 10 : 0,
                              ),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: tier.color.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: tier.color.withValues(
                                    alpha: unlocked ? 0.5 : 0.2,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          tier.rank,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: tier.color,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: unlocked
                                              ? PartnerTheme.primaryEmerald
                                                  .withValues(alpha: 0.14)
                                              : tier.color
                                                  .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          unlocked
                                              ? 'অর্জিত ✓'
                                              : 'বাকি ${PartnerFinanceService.toBn(remaining)} পয়েন্ট',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: unlocked
                                                ? PartnerTheme.primaryEmerald
                                                : tier.color,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    tier.benefit,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: mutedCol,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 7,
                                      backgroundColor:
                                          tier.color.withValues(alpha: 0.15),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        unlocked
                                            ? PartnerTheme.primaryEmerald
                                            : tier.color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Earning Rules Card (Admin Configurable)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.card_giftcard_rounded,
                            size: 18,
                            color: PartnerTheme.primaryBlue,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'পয়েন্ট অর্জনের নিয়মাবলি',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _ruleRow(
                        icon: Icons.person_add_alt_1_rounded,
                        color: PartnerTheme.primaryEmerald,
                        title: 'প্রতিটি কাস্টমার রেফারেল',
                        subtitle: 'নতুন ব্যক্তিগত ইউজার রেফার করলে',
                        points:
                            '+${PartnerFinanceService.toBn(_customerRefPts)} পয়েন্ট',
                        mutedCol: mutedCol,
                      ),
                      Divider(height: 16, color: borderCol),
                      _ruleRow(
                        icon: Icons.storefront_rounded,
                        color: PartnerTheme.primaryIndigo,
                        title: 'প্রতিটি ব্যবসায়িক রিসেলার রেফারেল',
                        subtitle: 'নতুন ব্যবসায়িক রিসেলার রেফার করলে',
                        points:
                            '+${PartnerFinanceService.toBn(_resellerRefPts)} পয়েন্ট',
                        mutedCol: mutedCol,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '* রিওয়ার্ড পয়েন্টের পরিমাণ অ্যাডমিন প্যানেল থেকে যেকোনো সময় বৃদ্ধি বা পরিবর্তন করা যাবে।',
                        style: TextStyle(
                          fontSize: 11,
                          color: mutedCol,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. History Header + Filter Chips
                const Text(
                  'রিওয়ার্ড পয়েন্ট হিস্ট্রি',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in const [
                        ('all', 'সব'),
                        ('customer', 'কাস্টমার রেফার'),
                        ('reseller', 'রিসেলার রেফার'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              f.$2,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            selected: _filter == f.$1,
                            onSelected: (_) => setState(() => _filter = f.$1),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // 4. History Items
                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 26,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.stars_outlined,
                          size: 38,
                          color: mutedCol.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'এখনো কোনো রিওয়ার্ড পয়েন্ট অর্জিত হয়নি',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'আপনার রেফারেল লিংক শেয়ার করে কাস্টমার (+১০) বা রিসেলার (+২০) যুক্ত করলেই পয়েন্ট জমা হবে।',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: mutedCol),
                        ),
                      ],
                    ),
                  )
                else
                  ...filtered.map((e) {
                    final isReseller = e['type'] == 'reseller';
                    final pts = (e['points'] as num?)?.toInt() ??
                        (isReseller ? _resellerRefPts : _customerRefPts);
                    final accent = isReseller
                        ? PartnerTheme.primaryIndigo
                        : PartnerTheme.primaryEmerald;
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
                            radius: 19,
                            backgroundColor: accent.withValues(alpha: 0.12),
                            child: Icon(
                              isReseller
                                  ? Icons.storefront_rounded
                                  : Icons.person_outline_rounded,
                              color: accent,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${e['title'] ?? (isReseller ? 'রিসেলার রেফারেল' : 'কাস্টমার রেফারেল')}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  _fmtDate('${e['date'] ?? ''}'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: mutedCol,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '+${PartnerFinanceService.toBn(pts)} পয়েন্ট',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: accent,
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

  Widget _ruleRow({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String points,
    required Color mutedCol,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: mutedCol),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            points,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
