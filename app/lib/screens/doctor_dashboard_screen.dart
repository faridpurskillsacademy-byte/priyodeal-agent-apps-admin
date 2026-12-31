import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'auth_screens.dart';

/// Stores doctor registration metadata so doctor logins immediately route
/// to the dedicated Doctor Dashboard with specialty, chambers, and serial queue.
class DoctorAccountStore {
  static const String _profileKey = 'doctor_account_profile_v1';
  static const String _serialsKey = 'doctor_dashboard_serials_v1';
  static const String _chambersKey = 'doctor_dashboard_chambers_v1';

  static const List<String> specialties = [
    'মেডিসিন বিশেষজ্ঞ',
    'শিশু রোগ বিশেষজ্ঞ',
    'গাইনি ও প্রসূতি বিশেষজ্ঞ',
    'হৃদরোগ (কার্ডিওলজি) বিশেষজ্ঞ',
    'নাক, কান ও গলা (ENT) বিশেষজ্ঞ',
    'চর্ম ও যৌন রোগ বিশেষজ্ঞ',
    'অর্থোপেডিক ও হাড়জোড় বিশেষজ্ঞ',
    'চক্ষু বিশেষজ্ঞ',
    'দন্ত (ডেন্টাল) বিশেষজ্ঞ',
    'সার্জারি বিশেষজ্ঞ',
    'নিউরোমেডিসিন বিশেষজ্ঞ',
    'ডায়াবেটিস ও হরমোন বিশেষজ্ঞ',
    'জেনারেল ফিজিশিয়ান',
  ];

  static Map<String, dynamic>? _cachedProfile;

  static Future<void> saveRegisteredDoctor({
    required String name,
    required String phone,
    required String email,
    required String qualification,
    required String specialty,
    required String chamber,
  }) async {
    final map = {
      'name': name.trim(),
      'phone': AuthService.normalizePhone(phone),
      'email': email.trim().toLowerCase(),
      'qualification': qualification.trim(),
      'specialty': specialty.trim(),
      'chamber': chamber.trim(),
      'visitFee': 500.0,
    };
    _cachedProfile = map;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileKey, jsonEncode(map));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> loadProfile() async {
    if (_cachedProfile != null) return _cachedProfile;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_profileKey);
      if (raw != null && raw.isNotEmpty) {
        _cachedProfile = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return _cachedProfile;
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> isCurrentAccountDoctor() async {
    final acc = AuthService.cachedAccount;
    if (acc == null) return false;
    // Server account_type is the source of truth (doctor accounts used to
    // register as business, so the specialty in shop_name is the legacy
    // signal for accounts approved before the backfill).
    if (acc.isDoctor || specialties.contains(acc.shopName.trim())) {
      return true;
    }
    final catStr = '${acc.businessCategoryName} ${acc.shopName}'.toLowerCase();
    if (catStr.contains('ডাক্তার') || catStr.contains('doctor')) {
      return true;
    }
    final prof = await loadProfile();
    if (prof == null) return false;
    final pPhone = AuthService.normalizePhone('${prof['phone'] ?? ''}');
    final aPhone = AuthService.normalizePhone(acc.phone);
    final pEmail = '${prof['email'] ?? ''}'.toLowerCase();
    final aEmail = acc.email.trim().toLowerCase();
    return (pPhone.isNotEmpty && pPhone == aPhone) ||
        (pEmail.isNotEmpty && pEmail == aEmail);
  }

  static Future<List<Map<String, dynamic>>> loadSerials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_serialsKey);
      if (raw != null && raw.isNotEmpty) {
        return (jsonDecode(raw) as List<dynamic>)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveSerials(List<Map<String, dynamic>> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_serialsKey, jsonEncode(list));
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> loadChambers(String defaultName) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_chambersKey);
      if (raw != null && raw.isNotEmpty) {
        return (jsonDecode(raw) as List<dynamic>)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    if (defaultName.trim().isNotEmpty) {
      return [
        {
          'name': defaultName.trim(),
          'location': AuthService.cachedAccount?.address ?? '',
          'phone': AuthService.cachedAccount?.phone ?? '',
          'time': 'বিকাল ৫টা – রাত ৯টা',
          'fee': 500.0,
        },
      ];
    }
    return [];
  }

  static Future<void> saveChambers(List<Map<String, dynamic>> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_chambersKey, jsonEncode(list));
    } catch (_) {}
  }
}

/// Dedicated 4-Tab Doctor Dashboard Screen (হোম | সিরিয়াল | চেম্বার | প্রোফাইল)
class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen> {
  int _tab = 0;
  Map<String, dynamic> _profile = {};
  List<Map<String, dynamic>> _serials = [];
  List<Map<String, dynamic>> _chambers = [];
  String _serialFilter = 'all'; // all, waiting, done
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final acc = AuthService.cachedAccount;
    final prof = await DoctorAccountStore.loadProfile() ??
        {
          'name': acc?.name ?? 'ডাক্তার',
          'qualification': 'MBBS',
          'specialty': DoctorAccountStore.specialties.first,
          'chamber': acc?.shopName ?? '',
          'phone': acc?.phone ?? '',
          'email': acc?.email ?? '',
          'visitFee': 500.0,
        };
    final serials = await DoctorAccountStore.loadSerials();
    final chambers =
        await DoctorAccountStore.loadChambers('${prof['chamber'] ?? ''}');
    if (!mounted) return;
    setState(() {
      _profile = prof;
      _serials = serials;
      _chambers = chambers;
    });
  }

  Future<void> _addPatientSerial() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final issueCtrl = TextEditingController();
    final feeCtrl = TextEditingController(
      text: ((_profile['visitFee'] as num?)?.toDouble() ?? 500).toStringAsFixed(0),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('নতুন রোগী সিরিয়াল যোগ করুন',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'রোগীর নাম *',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'মোবাইল নম্বর',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: issueCtrl,
                decoration: const InputDecoration(
                    labelText: 'প্রাথমিক সমস্যা',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: feeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'ভিজিট ফি (৳)',
                    prefixText: '৳ ',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('সিরিয়াল নিশ্চিত'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final nextNo = _serials.length + 1;
      final fee = double.tryParse(feeCtrl.text.trim()) ?? 500;
      setState(() {
        _serials.add({
          'serialNo': nextNo,
          'patientName': nameCtrl.text.trim(),
          'phone': phoneCtrl.text.trim(),
          'issue': issueCtrl.text.trim(),
          'fee': fee,
          'status': 'waiting',
          'date': PartnerFinanceService.formatBnDateTime(DateTime.now()),
        });
      });
      await DoctorAccountStore.saveSerials(_serials);
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
    issueCtrl.dispose();
    feeCtrl.dispose();
  }

  Future<void> _addChamber() async {
    final nameCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final timeCtrl = TextEditingController(text: 'বিকাল ৫টা – রাত ৯টা');
    final feeCtrl = TextEditingController(text: '500');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('নতুন চেম্বার যুক্ত করুন',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'চেম্বারের নাম *',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(
                    labelText: 'চেম্বারের লোকেশন *',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'যোগাযোগের নাম্বার',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: timeCtrl,
                decoration: const InputDecoration(
                    labelText: 'রোগী দেখার সময়',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: feeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'ভিজিট ফি (৳)',
                    prefixText: '৳ ',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('সংরক্ষণ করুন'),
          ),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        _chambers.add({
          'name': nameCtrl.text.trim(),
          'location': locCtrl.text.trim(),
          'phone': phoneCtrl.text.trim(),
          'time': timeCtrl.text.trim(),
          'fee': double.tryParse(feeCtrl.text.trim()) ?? 500,
        });
      });
      await DoctorAccountStore.saveChambers(_chambers);
    }
    nameCtrl.dispose();
    locCtrl.dispose();
    phoneCtrl.dispose();
    timeCtrl.dispose();
    feeCtrl.dispose();
  }

  Future<void> _toggleSerialStatus(int idx) async {
    setState(() {
      final cur = _serials[idx]['status'] == 'done';
      _serials[idx]['status'] = cur ? 'waiting' : 'done';
    });
    await DoctorAccountStore.saveSerials(_serials);
  }

  Future<void> _editDoctorProfile() async {
    final nameCtrl = TextEditingController(text: '${_profile['name'] ?? ''}');
    final qualCtrl = TextEditingController(text: '${_profile['qualification'] ?? ''}');
    final feeCtrl = TextEditingController(
      text: ((_profile['visitFee'] as num?)?.toDouble() ?? 500).toStringAsFixed(0),
    );
    String spec = DoctorAccountStore.specialties.contains('${_profile['specialty']}')
        ? '${_profile['specialty']}'
        : DoctorAccountStore.specialties.first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('ডাক্তার প্রোফাইল এডিট করুন',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ডাক্তারের নাম',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qualCtrl,
                  decoration: const InputDecoration(
                    labelText: 'শিক্ষাগত যোগ্যতা (যেমন: MBBS, FCPS)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: spec,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'বিশেষজ্ঞতা (স্পেশালিটি)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: DoctorAccountStore.specialties
                      .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => spec = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: feeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'ডিফল্ট ভিজিট ফি (৳)',
                    prefixText: '৳ ',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('আপডেট করুন'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final updated = Map<String, dynamic>.from(_profile)
        ..['name'] = nameCtrl.text.trim()
        ..['qualification'] = qualCtrl.text.trim()
        ..['specialty'] = spec
        ..['visitFee'] = double.tryParse(feeCtrl.text.trim()) ?? 500.0;
      await DoctorAccountStore.saveRegisteredDoctor(
        name: '${updated['name']}',
        phone: '${updated['phone'] ?? AuthService.cachedAccount?.phone ?? ''}',
        email: '${updated['email'] ?? AuthService.cachedAccount?.email ?? ''}',
        qualification: '${updated['qualification']}',
        specialty: spec,
        chamber: '${updated['chamber'] ?? ''}',
      );
      if (mounted) {
        setState(() => _profile = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ডাক্তার প্রোফাইল সফলভাবে আপডেট হয়েছে ✓'),
            backgroundColor: PartnerTheme.primaryEmerald,
          ),
        );
      }
    }
    nameCtrl.dispose();
    qualCtrl.dispose();
    feeCtrl.dispose();
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final totalCount = _serials.length;
    final doneCount = _serials.where((s) => s['status'] == 'done').length;
    final waitingCount = totalCount - doneCount;
    final todayIncome = _serials
        .where((s) => s['status'] == 'done')
        .fold(0.0, (sum, s) => sum + ((s['fee'] as num?)?.toDouble() ?? 0));

    final doctorName = '${_profile['name'] ?? AuthService.cachedAccount?.name ?? 'ডাক্তার'}';
    final qualification = '${_profile['qualification'] ?? ''}';
    final specialty = '${_profile['specialty'] ?? 'বিশেষজ্ঞ চিকিৎসক'}';

    Widget body;
    if (_tab == 0) {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Doctor Hero Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF0284C7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white24,
                      child: Icon(Icons.medical_services_rounded,
                          color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doctorName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (qualification.isNotEmpty)
                            Text(
                              qualification,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              specialty,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _miniStat('মোট সিরিয়াল', '${PartnerFinanceService.toBn(totalCount)} জন'),
                    const SizedBox(width: 8),
                    _miniStat('দেখা শেষ', '${PartnerFinanceService.toBn(doneCount)} জন'),
                    const SizedBox(width: 8),
                    _miniStat('বাকি রোগী', '${PartnerFinanceService.toBn(waitingCount)} জন'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Visit Income + Quick Actions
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
                      const Text('আজকের ভিজিট আয়',
                          style: TextStyle(fontSize: 11.5, color: Colors.grey)),
                      const SizedBox(height: 4),
                      Text(
                        PartnerFinanceService.formatTaka(todayIncome),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: _addPatientSerial,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: PartnerTheme.primaryBlue.withValues(alpha: 0.3)),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.person_add_alt_1_rounded,
                            color: PartnerTheme.primaryBlue, size: 22),
                        SizedBox(height: 4),
                        Text(
                          'নতুন রোগী সিরিয়াল',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'আজকের রোগী সিরিয়াল তালিকা',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _tab = 1),
                child: const Text('সব দেখুন'),
              ),
            ],
          ),
          if (_serials.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: [
                  Icon(Icons.event_note_outlined, size: 36, color: mutedCol),
                  const SizedBox(height: 8),
                  Text('আজকের এখনো কোনো রোগী সিরিয়াল নেই',
                      style: TextStyle(fontSize: 13, color: mutedCol)),
                ],
              ),
            )
          else
            ..._serials.asMap().entries.take(6).map((e) {
              final idx = e.key;
              final s = e.value;
              final isDone = s['status'] == 'done';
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
                      backgroundColor: (isDone
                              ? PartnerTheme.primaryEmerald
                              : PartnerTheme.primaryBlue)
                          .withValues(alpha: 0.14),
                      child: Text(
                        PartnerFinanceService.toBn(s['serialNo'] ?? idx + 1),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isDone
                              ? PartnerTheme.primaryEmerald
                              : PartnerTheme.primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${s['patientName'] ?? ''}',
                              style: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w600)),
                          if ('${s['issue'] ?? ''}'.isNotEmpty)
                            Text('${s['issue']}',
                                style: TextStyle(fontSize: 11.5, color: mutedCol)),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _toggleSerialStatus(idx),
                      child: Text(
                        isDone ? 'সম্পন্ন ✓' : 'সম্পন্ন করুন',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDone
                              ? PartnerTheme.primaryEmerald
                              : PartnerTheme.brandOrange,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      );
    } else if (_tab == 1) {
      final q = _query.trim().toLowerCase();
      final filtered = _serials.asMap().entries.where((e) {
        final s = e.value;
        if (_serialFilter == 'waiting' && s['status'] == 'done') return false;
        if (_serialFilter == 'done' && s['status'] != 'done') return false;
        if (q.isNotEmpty) {
          final hit = '${s['patientName']} ${s['phone']} ${s['issue']}'
              .toLowerCase()
              .contains(q);
          if (!hit) return false;
        }
        return true;
      }).toList();

      body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'রোগীর নাম বা মোবাইল খুঁজুন...',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                isDense: true,
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                for (final (id, label) in const [
                  ('all', 'সব'),
                  ('waiting', 'অপেক্ষমাণ'),
                  ('done', 'সম্পন্ন'),
                ]) ...[
                  ChoiceChip(
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    selected: _serialFilter == id,
                    onSelected: (_) => setState(() => _serialFilter = id),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text('কোনো রোগী সিরিয়াল পাওয়া যায়নি',
                        style: TextStyle(color: mutedCol)),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 80),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final entry = filtered[i];
                      final s = entry.value;
                      final isDone = s['status'] == 'done';
                      return ListTile(
                        tileColor: cardBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: borderCol),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: PartnerTheme.primaryBlue.withValues(alpha: 0.12),
                          child: Text(PartnerFinanceService.toBn(s['serialNo'] ?? i + 1)),
                        ),
                        title: Text('${s['patientName'] ?? ''}',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                            '${s['phone'] ?? ''} • ${s['issue'] ?? ''} • ${PartnerFinanceService.formatTaka((s['fee'] as num?)?.toDouble() ?? 0)}'),
                        trailing: TextButton(
                          onPressed: () => _toggleSerialStatus(entry.key),
                          child: Text(isDone ? 'সম্পন্ন ✓' : 'অপেক্ষমাণ'),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    } else if (_tab == 2) {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 80),
        children: [
          if (_chambers.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('কোনো চেম্বার যুক্ত নেই',
                    style: TextStyle(color: mutedCol)),
              ),
            )
          else
            ..._chambers.map(
              (c) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${c['name'] ?? ''}',
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    if ('${c['location'] ?? ''}'.isNotEmpty)
                      Text('লোকেশন: ${c['location']}',
                          style: TextStyle(fontSize: 12, color: mutedCol)),
                    if ('${c['phone'] ?? ''}'.isNotEmpty)
                      Text('ফোন: ${c['phone']}',
                          style: TextStyle(fontSize: 12, color: mutedCol)),
                    Text('সময়: ${c['time'] ?? ''}',
                        style: TextStyle(fontSize: 12, color: mutedCol)),
                    const SizedBox(height: 4),
                    Text(
                      'ভিজিট ফি: ${PartnerFinanceService.formatTaka((c['fee'] as num?)?.toDouble() ?? 500)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(doctorName,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('বিশেষজ্ঞতা: $specialty',
                    style: const TextStyle(
                        fontSize: 13, color: PartnerTheme.primaryBlue)),
                if (qualification.isNotEmpty)
                  Text('শিক্ষাগত যোগ্যতা: $qualification',
                      style: TextStyle(fontSize: 12.5, color: mutedCol)),
                const SizedBox(height: 6),
                Text('মোবাইল: ${_profile['phone'] ?? AuthService.cachedAccount?.phone ?? ''}',
                    style: TextStyle(fontSize: 12.5, color: mutedCol)),
                Text('ইমেইল: ${_profile['email'] ?? AuthService.cachedAccount?.email ?? ''}',
                    style: TextStyle(fontSize: 12.5, color: mutedCol)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _editDoctorProfile,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text(
                      'যোগ্যতা, বিশেষজ্ঞতা ও প্রোফাইল এডিট করুন',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _logout,
              style: ElevatedButton.styleFrom(
                backgroundColor: PartnerTheme.dangerRose,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('লগআউট করুন',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: RichText(
          text: const TextSpan(
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            children: [
              TextSpan(
                  text: 'Priyo',
                  style: TextStyle(color: PartnerTheme.primaryBlue)),
              TextSpan(
                  text: 'Deal',
                  style: TextStyle(color: PartnerTheme.brandOrange)),
              TextSpan(
                  text: ' ডাক্তার',
                  style: TextStyle(color: PartnerTheme.primaryBlue, fontSize: 14)),
            ],
          ),
        ),
      ),
      body: body,
      floatingActionButton: (_tab == 1 || _tab == 2)
          ? FloatingActionButton.extended(
              onPressed: _tab == 1 ? _addPatientSerial : _addChamber,
              icon: const Icon(Icons.add_rounded),
              label: Text(_tab == 1 ? 'নতুন সিরিয়াল' : 'নতুন চেম্বার'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'হোম'),
          NavigationDestination(
              icon: Icon(Icons.format_list_numbered_outlined),
              selectedIcon: Icon(Icons.format_list_numbered_rounded),
              label: 'সিরিয়াল'),
          NavigationDestination(
              icon: Icon(Icons.local_hospital_outlined),
              selectedIcon: Icon(Icons.local_hospital_rounded),
              label: 'চেম্বার'),
          NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'প্রোফাইল'),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String val) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
            const SizedBox(height: 2),
            Text(val,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
