import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

/// Persists Service Account sub-category ('tour' | 'house_rent') keyed by phone/email
/// so after registration/login the Home screen renders the matching role dashboard.
class ServiceRoleStore {
  static const String _prefKey = 'priyodeal_service_roles_v1';

  static String _norm(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static Future<void> saveRole({
    required String phone,
    required String email,
    required String role, // 'tour' | 'house_rent'
    String orgName = '',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      final Map<String, dynamic> map = (raw != null && raw.isNotEmpty)
          ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
          : <String, dynamic>{};
      final entry = {'role': role, 'orgName': orgName.trim()};
      final pKey = _norm(phone);
      final eKey = _norm(email);
      if (pKey.isNotEmpty) map[pKey] = entry;
      if (eKey.isNotEmpty) map[eKey] = entry;
      await prefs.setString(_prefKey, jsonEncode(map));
    } catch (_) {}
  }

  static Future<String?> currentServiceRole() async {
    final acc = AuthService.cachedAccount;
    if (acc == null || acc.isPersonal || acc.isDoctor) return null;
    // Server account_type is the source of truth (any device/reinstall).
    if (acc.isTour) return 'tour';
    if (acc.isHouseRent) return 'house_rent';
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final pKey = _norm(acc.phone);
          final eKey = _norm(acc.email);
          final found = (pKey.isNotEmpty ? decoded[pKey] : null) ??
              (eKey.isNotEmpty ? decoded[eKey] : null);
          if (found is Map && found['role'] != null) {
            return found['role'].toString();
          }
        }
      }
    } catch (_) {}
    return null;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 1. DOCTOR ACCOUNT HOME DASHBOARD (ডাক্তার অ্যাকাউন্ট হোম ড্যাশবোর্ড)
// ─────────────────────────────────────────────────────────────────────────────
class DoctorHomeDashboard extends StatefulWidget {
  const DoctorHomeDashboard({super.key});

  @override
  State<DoctorHomeDashboard> createState() => _DoctorHomeDashboardState();
}

class _DoctorHomeDashboardState extends State<DoctorHomeDashboard> {
  static const String _prefKey = 'priyodeal_doctor_dashboard_serials_v1';
  bool _onlineSerialOpen = true;
  double _chamberFee = 800;
  String _chamberTime = 'বিকাল ৫:০০ - রাত ৯:০০';

  List<Map<String, dynamic>> _serials = [
    {
      'serial': 1,
      'patient': 'মো. আরিফুল ইসলাম',
      'phone': '01711223344',
      'problem': 'জ্বর ও মাথাব্যথা (৩ দিন)',
      'slot': 'বিকাল ৫:১৫',
      'status': 'সম্পন্ন',
      'fee': 800.0,
    },
    {
      'serial': 2,
      'patient': 'তাসনিম আক্তার',
      'phone': '01812334455',
      'problem': 'শ্বাসকষ্ট ও কাশি',
      'slot': 'বিকাল ৫:৩০',
      'status': 'অপেক্ষমাণ',
      'fee': 800.0,
    },
    {
      'serial': 3,
      'patient': 'মাহমুদুল হাসান',
      'phone': '01913445566',
      'problem': 'রক্তচাপ ও ডায়াবেটিস চেকআপ',
      'slot': 'বিকাল ৫:৪৫',
      'status': 'অপেক্ষমাণ',
      'fee': 800.0,
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          _serials = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (mounted) setState(() {});
        }
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode(_serials));
    } catch (_) {}
  }

  Future<void> _addWalkInSerial() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final probCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'নতুন রোগীর সিরিয়াল যুক্ত করুন',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'রোগীর নাম *',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'মোবাইল নম্বর',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: probCtrl,
              decoration: const InputDecoration(
                labelText: 'সমস্যা / নোট',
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
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            child: const Text('যুক্ত করুন'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _serials.add({
          'serial': _serials.length + 1,
          'patient': nameCtrl.text.trim(),
          'phone': phoneCtrl.text.trim(),
          'problem': probCtrl.text.trim().isEmpty
              ? 'সাধারণ চেকআপ'
              : probCtrl.text.trim(),
          'slot': 'ওয়াক-ইন',
          'status': 'অপেক্ষমাণ',
          'fee': _chamberFee,
        });
      });
      await _save();
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
    probCtrl.dispose();
  }

  Future<void> _editChamberSettings() async {
    final feeCtrl = TextEditingController(text: _chamberFee.round().toString());
    final timeCtrl = TextEditingController(text: _chamberTime);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'চেম্বার ফি ও সময়সূচি',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: feeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'ভিজিট ফি (৳)',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: timeCtrl,
              decoration: const InputDecoration(
                labelText: 'রোগী দেখার সময়',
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
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            child: const Text('সেভ করুন'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _chamberFee = double.tryParse(feeCtrl.text.trim()) ?? _chamberFee;
        if (timeCtrl.text.trim().isNotEmpty) {
          _chamberTime = timeCtrl.text.trim();
        }
      });
    }
    feeCtrl.dispose();
    timeCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final acc = AuthService.cachedAccount;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const teal = Color(0xFF0D9488);

    final completed = _serials.where((s) => s['status'] == 'সম্পন্ন').length;
    final waiting = _serials.length - completed;
    final todayIncome = _serials
        .where((s) => s['status'] == 'সম্পন্ন')
        .fold<double>(
          0.0,
          (sum, s) => sum + ((s['fee'] as num?)?.toDouble() ?? _chamberFee),
        );

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        // Doctor Hero Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.medical_services_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (acc?.name.isNotEmpty == true)
                              ? acc!.name
                              : 'ডাক্তার ড্যাশবোর্ড',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          (acc?.shopName.isNotEmpty == true)
                              ? acc!.shopName
                              : 'বিশেষজ্ঞ চিকিৎসক',
                          style: const TextStyle(
                            color: Color(0xFFCCFBF1),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _onlineSerialOpen,
                    activeThumbColor: Colors.white,
                    onChanged: (v) => setState(() => _onlineSerialOpen = v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'চেম্বার সময়: $_chamberTime • ${_onlineSerialOpen ? 'অনলাইন সিরিয়াল চালু আছে' : 'সিরিয়াল বন্ধ আছে'}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4 Doctor Metric Cards
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: [
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.format_list_numbered_rounded,
              teal,
              'আজকের সিরিয়াল',
              '${PartnerFinanceService.toBn(_serials.length)} জন',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.hourglass_top_rounded,
              const Color(0xFFD97706),
              'অপেক্ষমাণ রোগী',
              '${PartnerFinanceService.toBn(waiting)} জন',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.payments_outlined,
              PartnerTheme.primaryBlue,
              'চেম্বার ফি',
              PartnerFinanceService.formatTaka(_chamberFee),
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.account_balance_wallet_outlined,
              PartnerTheme.primaryEmerald,
              'আজকের আয়',
              PartnerFinanceService.formatTaka(todayIncome),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Quick Actions
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _addWalkInSerial,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text(
                  'নতুন সিরিয়াল',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _editChamberSettings,
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: const Text(
                  'ফি ও সময়সূচি',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: teal,
                  side: const BorderSide(color: teal),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Today's Patient Serial Queue
        const Text(
          'আজকের রোগীর সিরিয়াল তালিকা',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        ...List.generate(_serials.length, (i) {
          final s = _serials[i];
          final done = s['status'] == 'সম্পন্ন';
          return Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: (done ? PartnerTheme.primaryEmerald : teal)
                      .withValues(alpha: 0.14),
                  child: Text(
                    '#${PartnerFinanceService.toBn((s['serial'] as num).toInt())}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: done ? PartnerTheme.primaryEmerald : teal,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['patient'].toString(),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${s['problem']} • ${s['slot']}',
                        style: TextStyle(fontSize: 11.5, color: mutedCol),
                      ),
                      if ((s['phone'] ?? '').toString().isNotEmpty)
                        Text(
                          s['phone'].toString(),
                          style: TextStyle(fontSize: 11, color: mutedCol),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    setState(() {
                      _serials[i]['status'] = done ? 'অপেক্ষমাণ' : 'সম্পন্ন';
                    });
                    await _save();
                  },
                  style: TextButton.styleFrom(
                    backgroundColor: (done ? PartnerTheme.primaryEmerald : teal)
                        .withValues(alpha: 0.12),
                    foregroundColor: done ? PartnerTheme.primaryEmerald : teal,
                  ),
                  child: Text(
                    done ? 'সম্পন্ন ✓' : 'সম্পন্ন করুন',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. TOUR & TRAVELS SERVICE ACCOUNT HOME DASHBOARD
// ─────────────────────────────────────────────────────────────────────────────
class TourOrganizerHomeDashboard extends StatefulWidget {
  const TourOrganizerHomeDashboard({super.key});

  @override
  State<TourOrganizerHomeDashboard> createState() =>
      _TourOrganizerHomeDashboardState();
}

class _TourOrganizerHomeDashboardState
    extends State<TourOrganizerHomeDashboard> {
  static const String _prefKey = 'priyodeal_tour_org_packages_v1';

  List<Map<String, dynamic>> _packages = [
    {
      'title': 'কক্সবাজার ৩ দিন ২ রাত প্যাকেজ',
      'route': 'ঢাকা → কক্সবাজার',
      'duration': '৩ দিন ২ রাত',
      'singlePrice': 6500.0,
      'couplePrice': 7475.0,
      'totalSeats': 40,
      'bookedSeats': 18,
      'active': true,
    },
    {
      'title': 'সাজেক ভ্যালি গ্রুপ ট্যুর',
      'route': 'ঢাকা → সাজেক ভ্যালি',
      'duration': '২ দিন ১ রাত',
      'singlePrice': 5200.0,
      'couplePrice': 5980.0,
      'totalSeats': 40,
      'bookedSeats': 26,
      'active': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          _packages = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (mounted) setState(() {});
        }
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode(_packages));
    } catch (_) {}
  }

  Future<void> _addNewTourPackage() async {
    final titleCtrl = TextEditingController();
    final routeCtrl = TextEditingController();
    final durCtrl = TextEditingController(text: '২ দিন ১ রাত');
    final singleCtrl = TextEditingController(text: '5500');
    final coupleCtrl = TextEditingController(text: '6500');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'নতুন ট্যুর প্যাকেজ যুক্ত করুন',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'প্যাকেজের নাম *',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: routeCtrl,
                decoration: const InputDecoration(
                  labelText: 'রুট (যেমন: ঢাকা → সিলেট) *',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: durCtrl,
                decoration: const InputDecoration(
                  labelText: 'সময়কাল',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: singleCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'সিঙ্গেল ভাড়া (৳)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: coupleCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'কাপল ভাড়া (৳)',
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
            ),
            child: const Text('পাবলিশ করুন'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _packages.insert(0, {
          'title': titleCtrl.text.trim(),
          'route': routeCtrl.text.trim().isEmpty
              ? 'ঢাকা → কক্সবাজার'
              : routeCtrl.text.trim(),
          'duration': durCtrl.text.trim(),
          'singlePrice': double.tryParse(singleCtrl.text.trim()) ?? 5500.0,
          'couplePrice': double.tryParse(coupleCtrl.text.trim()) ?? 6500.0,
          'totalSeats': 40,
          'bookedSeats': 0,
          'active': true,
        });
      });
      await _save();
    }
    titleCtrl.dispose();
    routeCtrl.dispose();
    durCtrl.dispose();
    singleCtrl.dispose();
    coupleCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final acc = AuthService.cachedAccount;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const purple = Color(0xFF7C3AED);

    final runningCount = _packages.where((p) => p['active'] == true).length;
    final totalBooked = _packages.fold<int>(
      0,
      (s, p) => s + ((p['bookedSeats'] as num?)?.toInt() ?? 0),
    );
    final totalAvailable = _packages.fold<int>(
      0,
      (s, p) =>
          s +
          (((p['totalSeats'] as num?)?.toInt() ?? 40) -
              ((p['bookedSeats'] as num?)?.toInt() ?? 0)),
    );
    final estRevenue = _packages.fold<double>(
      0.0,
      (s, p) =>
          s +
          (((p['bookedSeats'] as num?)?.toInt() ?? 0) *
              ((p['singlePrice'] as num?)?.toDouble() ?? 0.0)),
    );

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        // Tour Organizer Hero Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF5B21B6), Color(0xFF7C3AED)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.flight_takeoff_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (acc?.shopName.isNotEmpty == true)
                          ? acc!.shopName
                          : 'ট্যুর অ্যান্ড ট্রাভেলস ড্যাশবোর্ড',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'রানিং ট্যুর: ${PartnerFinanceService.toBn(runningCount)}টি • ★ ৪.৮ রেটিং',
                      style: const TextStyle(
                        color: Color(0xFFEDE9FE),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4 Metrics
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: [
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.explore_rounded,
              purple,
              'চলমান ট্যুর',
              '${PartnerFinanceService.toBn(runningCount)}টি',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.event_seat_rounded,
              PartnerTheme.primaryBlue,
              'বুকড সিট',
              '${PartnerFinanceService.toBn(totalBooked)}টি',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.chair_alt_rounded,
              PartnerTheme.primaryEmerald,
              'ফাঁকা সিট',
              '${PartnerFinanceService.toBn(totalAvailable)}টি',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.account_balance_wallet_outlined,
              const Color(0xFFD97706),
              'মোট বুকিং আয়',
              PartnerFinanceService.formatTaka(estRevenue),
            ),
          ],
        ),
        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _addNewTourPackage,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
            label: const Text(
              'নতুন ট্যুর প্যাকেজ যুক্ত করুন (৪০ সিট)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: purple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          'আমার ট্যুর প্যাকেজসমূহ',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        ...List.generate(_packages.length, (i) {
          final p = _packages[i];
          final active = p['active'] == true;
          final booked = (p['bookedSeats'] as num?)?.toInt() ?? 0;
          final total = (p['totalSeats'] as num?)?.toInt() ?? 40;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p['title'].toString(),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Switch(
                      value: active,
                      activeThumbColor: purple,
                      onChanged: (v) async {
                        setState(() => _packages[i]['active'] = v);
                        await _save();
                      },
                    ),
                  ],
                ),
                Text(
                  '${p['route']} • ${p['duration']}',
                  style: TextStyle(fontSize: 12, color: mutedCol),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      'সিঙ্গেল: ${PartnerFinanceService.formatTaka((p['singlePrice'] as num).toDouble())} • কাপল: ${PartnerFinanceService.formatTaka((p['couplePrice'] as num).toDouble())}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  'সিট অবস্থা: বুকড ${PartnerFinanceService.toBn(booked)} / ${PartnerFinanceService.toBn(total)} • ফাঁকা ${PartnerFinanceService.toBn(total - booked)}টি',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: PartnerTheme.primaryEmerald,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. HOUSE RENT / TO-LET SERVICE ACCOUNT HOME DASHBOARD
// ─────────────────────────────────────────────────────────────────────────────
class HouseRentOwnerHomeDashboard extends StatefulWidget {
  const HouseRentOwnerHomeDashboard({super.key});

  @override
  State<HouseRentOwnerHomeDashboard> createState() =>
      _HouseRentOwnerHomeDashboardState();
}

class _HouseRentOwnerHomeDashboardState
    extends State<HouseRentOwnerHomeDashboard> {
  static const String _prefKey = 'priyodeal_owner_tolet_listings_v1';

  List<Map<String, dynamic>> _properties = [
    {
      'title': '৩ বেডরুম আধুনিক ফ্যামিলি ফ্ল্যাট',
      'type': 'ফ্যামিলি',
      'location': 'ঢাকা • মিরপুর ১০',
      'rent': 16500.0,
      'booked': false,
      'visits': 4,
    },
    {
      'title': '২ বেডরুম আলো-বাতাসযুক্ত ফ্ল্যাট',
      'type': 'ফ্যামিলি',
      'location': 'ঢাকা • উত্তরা সেক্টর ৭',
      'rent': 12000.0,
      'booked': true,
      'visits': 2,
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          _properties = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (mounted) setState(() {});
        }
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode(_properties));
    } catch (_) {}
  }

  Future<void> _addNewToLet() async {
    final titleCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final rentCtrl = TextEditingController(text: '15000');
    String type = 'ফ্যামিলি';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'নতুন টু-লেট বিজ্ঞাপন দিন',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'বাসার শিরোনাম *',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    labelText: 'এলাকা ও ঠিকানা *',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rentCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'মাসিক ভাড়া (৳)',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final t in const [
                      'ফ্যামিলি',
                      'ব্যাচেলর',
                      'অফিস স্পেস',
                      'সাবলেট',
                    ])
                      ChoiceChip(
                        label: Text(t, style: const TextStyle(fontSize: 11.5)),
                        selected: type == t,
                        selectedColor: const Color(0xFFEA580C),
                        labelStyle: TextStyle(
                          color: type == t ? Colors.white : null,
                        ),
                        onSelected: (_) => setDlg(() => type = t),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল'),
            ),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEA580C),
                foregroundColor: Colors.white,
              ),
              child: const Text('পাবলিশ করুন'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _properties.insert(0, {
          'title': titleCtrl.text.trim(),
          'type': type,
          'location': locCtrl.text.trim().isEmpty
              ? 'ঢাকা'
              : locCtrl.text.trim(),
          'rent': double.tryParse(rentCtrl.text.trim()) ?? 15000.0,
          'booked': false,
          'visits': 0,
        });
      });
      await _save();
    }
    titleCtrl.dispose();
    locCtrl.dispose();
    rentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final acc = AuthService.cachedAccount;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const orange = Color(0xFFEA580C);

    final onlineCount = _properties.where((p) => p['booked'] != true).length;
    final bookedCount = _properties.where((p) => p['booked'] == true).length;
    final totalVisits = _properties.fold<int>(
      0,
      (s, p) => s + ((p['visits'] as num?)?.toInt() ?? 0),
    );
    final monthlyRent = _properties
        .where((p) => p['booked'] == true)
        .fold<double>(0.0, (s, p) => s + ((p['rent'] as num?)?.toDouble() ?? 0));

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        // House Rent Owner Hero Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFC2410C), Color(0xFFEA580C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.home_work_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (acc?.shopName.isNotEmpty == true)
                          ? acc!.shopName
                          : 'বাসা ভাড়া (To-Let) ড্যাশবোর্ড',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'অনলাইন: ${PartnerFinanceService.toBn(onlineCount)}টি • বুকড: ${PartnerFinanceService.toBn(bookedCount)}টি',
                      style: const TextStyle(
                        color: Color(0xFFFFEDD5),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4 Metrics
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: [
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.check_circle_outline_rounded,
              PartnerTheme.primaryEmerald,
              'অনলাইনে আছে',
              '${PartnerFinanceService.toBn(onlineCount)}টি',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.lock_outline_rounded,
              orange,
              'বুকড হয়েছে',
              '${PartnerFinanceService.toBn(bookedCount)}টি',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.event_available_rounded,
              PartnerTheme.primaryBlue,
              'ভিজিট আবেদন',
              '${PartnerFinanceService.toBn(totalVisits)}টি',
            ),
            _metricCard(
              cardBg,
              borderCol,
              mutedCol,
              Icons.payments_outlined,
              const Color(0xFF7C3AED),
              'মাসিক ভাড়া আয়',
              PartnerFinanceService.formatTaka(monthlyRent),
            ),
          ],
        ),
        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _addNewToLet,
            icon: const Icon(Icons.add_home_work_rounded, size: 19),
            label: const Text(
              'নতুন বাসা ভাড়া (To-Let) যুক্ত করুন',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          'আমার বাসা ও ফ্ল্যাটের তালিকা',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        ...List.generate(_properties.length, (i) {
          final p = _properties[i];
          final booked = p['booked'] == true;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        p['type'].toString(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: orange,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${PartnerFinanceService.formatTaka((p['rent'] as num).toDouble())} / মাস',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: orange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  p['title'].toString(),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${p['location']} • ভিজিট আবেদন: ${PartnerFinanceService.toBn((p['visits'] as num?)?.toInt() ?? 0)}টি',
                  style: TextStyle(fontSize: 11.5, color: mutedCol),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      booked ? 'অবস্থা: বুকড' : 'অবস্থা: অনলাইনে খালি আছে',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: booked
                            ? const Color(0xFFDC2626)
                            : PartnerTheme.primaryEmerald,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        setState(() => _properties[i]['booked'] = !booked);
                        await _save();
                      },
                      child: Text(
                        booked ? 'খালি করুন' : 'বুকড মার্ক করুন',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

Widget _metricCard(
  Color cardBg,
  Color borderCol,
  Color mutedCol,
  IconData icon,
  Color color,
  String label,
  String value,
) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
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
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: mutedCol),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
