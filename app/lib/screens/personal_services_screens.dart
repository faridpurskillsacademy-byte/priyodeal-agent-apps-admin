import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/business_category_service.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/account_picker_sheet.dart';
import '../widgets/product_image_thumb.dart';
import '../widgets/withdraw_password_guard.dart';
import 'personal_budget_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 0A. GLOBAL LOCATION STORE (বিভাগ, জেলা, উপজেলা — সারা অ্যাপে সিঙ্ক)
// ─────────────────────────────────────────────────────────────────────────────
class AppLocationStore {
  static const String _prefKey = 'personal_shopping_location_v1';

  static final ValueNotifier<
    ({String division, String district, String upazila})
  >
  notifier = ValueNotifier((
    division: 'সব বিভাগ',
    district: 'সব জেলা',
    upazila: 'সব উপজেলা',
  ));

  static const Map<String, Map<String, List<String>>> bdLocations = {
    'সব বিভাগ': {
      'সব জেলা': ['সব উপজেলা'],
    },
    'ঢাকা': {
      'সব জেলা': ['সব উপজেলা'],
      'ঢাকা': [
        'সব উপজেলা',
        'ধানমন্ডি',
        'গুলশান',
        'মিরপুর',
        'উত্তরা',
        'মোহাম্মদপুর',
        'সাভার',
        'কেরানীগঞ্জ',
      ],
      'গাজীপুর': ['সব উপজেলা', 'গাজীপুর সদর', 'টঙ্গী', 'কালিয়াকৈর', 'শ্রীপুর'],
      'নারায়ণগঞ্জ': [
        'সব উপজেলা',
        'নারায়ণগঞ্জ সদর',
        'ফতুল্লা',
        'সিদ্ধিরগঞ্জ',
        'রূপগঞ্জ',
      ],
      'টাঙ্গাইল': [
        'সব উপজেলা',
        'টাঙ্গাইল সদর',
        'মির্জাপুর',
        'সখিপুর',
        'কালিহাতী',
      ],
      'নরসিংদী': ['সব উপজেলা', 'নরসিংদী সদর', 'মাধবদী', 'পলাশ', 'শিবপুর'],
      'ফরিদপুর': ['সব উপজেলা', 'ফরিদপুর সদর', 'ভাঙ্গা', 'বোয়ালমারী'],
    },
    'চট্টগ্রাম': {
      'সব জেলা': ['সব উপজেলা'],
      'চট্টগ্রাম': [
        'সব উপজেলা',
        'কোতোয়ালী',
        'পাঁচলাইশ',
        'হালিশহর',
        'পতেঙ্গা',
        'সীতাকুণ্ড',
        'হাটহাজারী',
      ],
      'কক্সবাজার': [
        'সব উপজেলা',
        'কক্সবাজার সদর',
        'চকরিয়া',
        'উখিয়া',
        'টেকনাফ',
      ],
      'কুমিল্লা': [
        'সব উপজেলা',
        'কুমিল্লা সদর',
        'চৌদ্দগ্রাম',
        'দাউদকান্দি',
        'লাকসাম',
      ],
      'নোয়াখালী': ['সব উপজেলা', 'নোয়াখালী সদর', 'বেগমগঞ্জ', 'চাটখিল'],
      'ফেনী': ['সব উপজেলা', 'ফেনী সদর', 'ছাগলনাইয়া', 'দাগনভূঞা'],
    },
    'রাজশাহী': {
      'সব জেলা': ['সব উপজেলা'],
      'রাজশাহী': ['সব উপজেলা', 'বোয়ালিয়া', 'মতিহার', 'পবা', 'গোদাগাড়ী'],
      'বগুড়া': ['সব উপজেলা', 'বগুড়া সদর', 'শেরপুর', 'শিবগঞ্জ'],
      'পাবনা': ['সব উপজেলা', 'পাবনা সদর', 'ঈশ্বরদী', 'বেড়া'],
      'সিরাজগঞ্জ': ['সব উপজেলা', 'সিরাজগঞ্জ সদর', 'উল্লাপাড়া', 'শাহজাদপুর'],
    },
    'খুলনা': {
      'সব জেলা': ['সব উপজেলা'],
      'খুলনা': ['সব উপজেলা', 'খুলনা সদর', 'সোনাডাঙ্গা', 'দৌলতপুর'],
      'যশোর': ['সব উপজেলা', 'যশোর সদর', 'বেনাপোল', 'অভয়নগর'],
      'সাতক্ষীরা': ['সব উপজেলা', 'সাতক্ষীরা সদর', 'শ্যামনগর', 'কালীগঞ্জ'],
    },
    'সিলেট': {
      'সব জেলা': ['সব উপজেলা'],
      'সিলেট': ['সব উপজেলা', 'সিলেট সদর', 'বিয়ানীবাজার', 'গোলাপগঞ্জ'],
      'মৌলভীবাজার': ['সব উপজেলা', 'মৌলভীবাজার সদর', 'শ্রীমঙ্গল', 'কুলাউড়া'],
      'হবিগঞ্জ': ['সব উপজেলা', 'হবিগঞ্জ সদর', 'নবীগঞ্জ', 'মাধবপুর'],
    },
    'বরিশাল': {
      'সব জেলা': ['সব উপজেলা'],
      'বরিশাল': ['সব উপজেলা', 'বরিশাল সদর', 'বাকেরগঞ্জ', 'গৌরনদী'],
      'পটুয়াখালী': ['সব উপজেলা', 'পটুয়াখালী সদর', 'কলাপাড়া', 'গলাচিপা'],
    },
    'রংপুর': {
      'সব জেলা': ['সব উপজেলা'],
      'রংপুর': ['সব উপজেলা', 'রংপুর সদর', 'মিঠাপুকুর', 'পীরগঞ্জ'],
      'দিনাজপুর': ['সব উপজেলা', 'দিনাজপুর সদর', 'পার্বতীপুর', 'বিরামপুর'],
    },
    'ময়মনসিংহ': {
      'সব জেলা': ['সব উপজেলা'],
      'ময়মনসিংহ': ['সব উপজেলা', 'ময়মনসিংহ সদর', 'ত্রিশাল', 'ভালুকা'],
      'জামালপুর': ['সব উপজেলা', 'জামালপুর সদর', 'সরিষাবাড়ী', 'ইসলামপুর'],
    },
  };

  static bool get isNationwide => notifier.value.division == 'সব বিভাগ';

  static String get shortLabel {
    final v = notifier.value;
    if (v.upazila != 'সব উপজেলা') return v.upazila;
    if (v.district != 'সব জেলা') return v.district;
    if (v.division != 'সব বিভাগ') return v.division;
    return 'সারা দেশ';
  }

  static bool matchesLocation(String? text) {
    final v = notifier.value;
    if (v.division == 'সব বিভাগ') return true;
    final hay = (text ?? '').trim().toLowerCase();
    if (hay.isEmpty) return false;
    if (v.upazila != 'সব উপজেলা') {
      return hay.contains(v.upazila.toLowerCase());
    }
    if (v.district != 'সব জেলা') {
      return hay.contains(v.district.toLowerCase());
    }
    return hay.contains(v.division.toLowerCase());
  }

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey) ??
          prefs.getString('personal_profile_extra_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final div = decoded['division']?.toString() ?? 'সব বিভাগ';
          final dist = decoded['district']?.toString() ?? 'সব জেলা';
          final upz = (decoded['upazila'] ?? decoded['thana'])?.toString() ??
              'সব উপজেলা';
          if (bdLocations.containsKey(div)) {
            final dists = bdLocations[div]!;
            final validDist = dists.containsKey(dist) ? dist : 'সব জেলা';
            final upzs = dists[validDist] ?? ['সব উপজেলা'];
            final validUpz = upzs.contains(upz) ? upz : 'সব উপজেলা';
            notifier.value = (
              division: div,
              district: validDist,
              upazila: validUpz,
            );
          }
        }
      }
    } catch (_) {}
  }

  static Future<void> save(
    String division,
    String district,
    String upazila,
  ) async {
    notifier.value = (division: division, district: district, upazila: upazila);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefKey,
        jsonEncode({
          'division': division,
          'district': district,
          'upazila': upazila,
        }),
      );
    } catch (_) {}
  }

  static void openPicker(BuildContext context) {
    final searchCtrl = TextEditingController();
    final customAreaCtrl = TextEditingController();
    String query = '';
    String? drillDivision;
    String? drillDistrict;

    final popularDivisions = bdLocations.keys
        .where((k) => k != 'সব বিভাগ')
        .toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final borderCol = isDark
              ? const Color(0xFF23304A)
              : const Color(0xFFE6EBF4);
          final mutedCol = isDark
              ? const Color(0xFF94A3B8)
              : const Color(0xFF64748B);
          final qLow = query.trim().toLowerCase();

          // Build selectable rows based on search or drill level
          final List<({String title, String sub, VoidCallback onTap})> rows =
              [];
          if (qLow.isNotEmpty) {
            if ('সারা দেশ বাংলাদেশ all bangladesh'.contains(qLow)) {
              rows.add((
                title: 'সারা দেশ (বাংলাদেশ)',
                sub: 'সারা দেশের সকল দোকান ও পণ্য',
                onTap: () async {
                  await save('সব বিভাগ', 'সব জেলা', 'সব উপজেলা');
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ));
            }
            for (final div in popularDivisions) {
              if (div.toLowerCase().contains(qLow)) {
                rows.add((
                  title: '$div, বাংলাদেশ',
                  sub: 'বিভাগ',
                  onTap: () async {
                    await save(div, 'সব জেলা', 'সব উপজেলা');
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ));
              }
              final dists = bdLocations[div]!;
              for (final dist in dists.keys.where((k) => k != 'সব জেলা')) {
                if (dist.toLowerCase().contains(qLow)) {
                  rows.add((
                    title: '$dist, $div',
                    sub: 'জেলা',
                    onTap: () async {
                      await save(div, dist, 'সব উপজেলা');
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ));
                }
                for (final upz in dists[dist]!.where((u) => u != 'সব উপজেলা')) {
                  if (upz.toLowerCase().contains(qLow)) {
                    rows.add((
                      title: '$upz, $dist',
                      sub: 'থানা / উপজেলা',
                      onTap: () async {
                        await save(div, dist, upz);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    ));
                  }
                }
              }
            }
          } else if (drillDivision == null) {
            rows.add((
              title: 'সারা দেশ (বাংলাদেশ)',
              sub: 'সারা দেশের সকল দোকান ও পণ্য দেখুন',
              onTap: () async {
                await save('সব বিভাগ', 'সব জেলা', 'সব উপজেলা');
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ));
            for (final div in popularDivisions) {
              rows.add((
                title: '$div, বাংলাদেশ',
                sub: '',
                onTap: () => setSheet(() => drillDivision = div),
              ));
            }
          } else if (drillDistrict == null) {
            final div = drillDivision!;
            rows.add((
              title: 'সম্পূর্ণ $div বিভাগ',
              sub: 'সব জেলা',
              onTap: () async {
                await save(div, 'সব জেলা', 'সব উপজেলা');
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ));
            for (final dist in bdLocations[div]!.keys.where(
              (k) => k != 'সব জেলা',
            )) {
              rows.add((
                title: '$dist জেলা',
                sub: div,
                onTap: () => setSheet(() => drillDistrict = dist),
              ));
            }
          } else {
            final div = drillDivision!;
            final dist = drillDistrict!;
            rows.add((
              title: 'সম্পূর্ণ $dist জেলা',
              sub: 'সব থানা/উপজেলা',
              onTap: () async {
                await save(div, dist, 'সব উপজেলা');
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ));
            for (final upz
                in (bdLocations[div]![dist] ?? const <String>[]).where(
                  (u) => u != 'সব উপজেলা',
                )) {
              rows.add((
                title: upz,
                sub: '$dist, $div',
                onTap: () async {
                  await save(div, dist, upz);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ));
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: FractionallySizedBox(
              heightFactor: 0.78,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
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
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    // Header with teal location badge
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: Color(0xFF0D9488),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'আপনার লোকেশন নির্বাচন করুন',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'এলাকা ভিত্তিক ডাক্তার ও শপের সেবা দেখতে নির্বাচন করুন',
                                style: TextStyle(fontSize: 12, color: mutedCol),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Search bar: শহর বা এলাকা খুঁজুন...
                    TextField(
                      controller: searchCtrl,
                      onChanged: (v) => setSheet(() => query = v),
                      decoration: InputDecoration(
                        hintText: 'শহর বা এলাকা খুঁজুন...',
                        hintStyle: TextStyle(fontSize: 13.5, color: mutedCol),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF0D9488),
                          size: 21,
                        ),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  searchCtrl.clear();
                                  setSheet(() => query = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF151E32)
                            : const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderCol),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderCol),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Breadcrumb / section header
                    Row(
                      children: [
                        if (drillDivision != null && qLow.isEmpty)
                          InkWell(
                            onTap: () => setSheet(() {
                              if (drillDistrict != null) {
                                drillDistrict = null;
                              } else {
                                drillDivision = null;
                              }
                            }),
                            child: const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 18,
                                color: Color(0xFF0D9488),
                              ),
                            ),
                          ),
                        Text(
                          qLow.isNotEmpty
                              ? 'খোঁজার ফলাফল'
                              : (drillDistrict != null
                                    ? '$drillDistrict — থানা / উপজেলা নির্বাচন'
                                    : (drillDivision != null
                                          ? '$drillDivision বিভাগ — জেলা নির্বাচন'
                                          : 'জনপ্রিয় বিভাগ ও শহরসমূহ')),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: mutedCol,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // List of cities/divisions/upazilas
                    Expanded(
                      child: ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: borderCol),
                        itemBuilder: (_, i) {
                          final r = rows[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            leading: Icon(
                              Icons.location_on_outlined,
                              size: 20,
                              color: mutedCol,
                            ),
                            title: Text(
                              r.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: r.sub.isNotEmpty
                                ? Text(
                                    r.sub,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: mutedCol,
                                    ),
                                  )
                                : null,
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: mutedCol,
                            ),
                            onTap: r.onTap,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Bottom pinned custom area input + সেভ button
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: customAreaCtrl,
                            decoration: InputDecoration(
                              hintText: 'নিজস্ব এলাকা/উপজেলা লিখুন...',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: mutedCol,
                              ),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: borderCol),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: borderCol),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            onPressed: () async {
                              final txt = customAreaCtrl.text.trim();
                              if (txt.isEmpty) return;
                              await save(
                                drillDivision ?? 'ঢাকা',
                                drillDistrict ?? 'সব জেলা',
                                txt,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D9488),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'সেভ',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Compact top-right location pill widget synced to [notifier].
  static Widget compactButton(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: notifier,
      builder: (ctx, val, _) => InkWell(
        onTap: () => openPicker(ctx),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: PartnerTheme.primaryBlue.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 14,
                color: PartnerTheme.primaryBlue,
              ),
              const SizedBox(width: 3),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 84),
                child: Text(
                  shortLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: PartnerTheme.primaryBlue,
                  ),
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
// 0B. PERSONAL SUBSCRIPTION STORE & SCREEN (মাসিক ও বাৎসরিক প্যাকেজ)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalSubscriptionStore {
  static const String _prefKey = 'personal_subscription_v1';

  static Future<String?> activePlan() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final p = prefs.getString(_prefKey);
      if (p != null && p.isNotEmpty) return p;
    } catch (_) {}
    return null;
  }

  static Future<bool> isActive() async => (await activePlan()) != null;

  static Future<void> activate(String planName) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, planName);
    } catch (_) {}
  }
}

class PersonalSubscriptionScreen extends StatefulWidget {
  const PersonalSubscriptionScreen({super.key});

  @override
  State<PersonalSubscriptionScreen> createState() =>
      _PersonalSubscriptionScreenState();
}

class _PersonalSubscriptionScreenState
    extends State<PersonalSubscriptionScreen> {
  String? _activePlan;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await PersonalSubscriptionStore.activePlan();
    if (mounted) setState(() => _activePlan = p);
  }

  Future<void> _selectPlan(String planKey, String label) async {
    await PersonalSubscriptionStore.activate(planKey);
    await _load();
    if (!mounted) return;
    final isPersonal = AuthService.isPersonalAccount;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isPersonal
              ? '$label সফলভাবে চালু হয়েছে! এখন ওয়ালেট থেকে টাকা উত্তোলন করতে পারবেন।'
              : '$label সফলভাবে চালু হয়েছে! এখন অনলাইন শপে পণ্য বিক্রি ও রেফারেল থেকে অতিরিক্ত আয় করতে পারবেন।',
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
    final isPersonal = AuthService.isPersonalAccount;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isPersonal
              ? 'সাবস্ক্রিপশন প্যাকেজ'
              : 'ব্যবসায়িক সাবস্ক্রিপশন প্যাকেজ',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF0057FF)],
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
                    const Icon(
                      Icons.workspace_premium_rounded,
                      color: Colors.amber,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isPersonal
                          ? 'প্রিয়ডিল মেম্বারশিপ'
                          : 'প্রিয়ডিল বিজনেস সাবস্ক্রিপশন',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _activePlan == null
                      ? (isPersonal
                            ? 'ক্যাশব্যাক ওয়ালেট থেকে টাকা উত্তোলন ও বিশেষ রেফারেল সুবিধা পেতে নিচের যেকোনো একটি প্যাকেজ চালু করুন।'
                            : 'সাবস্ক্রিপশন চালু করলেই অনলাইন শপে পণ্য বিক্রি করার পূর্ণাঙ্গ সুবিধা এবং রেফারেলের মাধ্যমে অতিরিক্ত আয়ের সুযোগ পাবেন।')
                      : 'আপনার বর্তমান সক্রিয় প্যাকেজ: ${_activePlan == 'yearly' ? 'বাৎসরিক প্যাকেজ' : 'মাসিক প্যাকেজ'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _planCard(
            cardBg: cardBg,
            borderCol: borderCol,
            mutedCol: mutedCol,
            title: isPersonal ? 'মাসিক প্যাকেজ' : 'বিজনেস মাসিক প্যাকেজ',
            price: isPersonal ? '৳৯৯ / মাস' : '৳২৯৯ / মাস',
            badge: 'মাসিক',
            accent: PartnerTheme.primaryBlue,
            isActive: _activePlan == 'monthly',
            perks: isPersonal
                ? const [
                    'ক্যাশব্যাক ওয়ালেট থেকে টাকা উত্তোলন সুবিধা',
                    '৩ জেনারেশন রেফারেল কমিশন ট্র্যাকিং',
                    'সব ডিল ও ডাক্তার সিরিয়ালে অগ্রাধিকার',
                  ]
                : const [
                    'অনলাইন শপে পণ্য তালিকাভুক্ত ও বিক্রির পূর্ণাঙ্গ সুবিধা',
                    'রেফারেলের মাধ্যমে অতিরিক্ত আয় (৩ জেনারেশন কমিশন)',
                    'অনলাইন অর্ডার ট্র্যাকিং ও সরাসরি পেমেন্ট সেটেলমেন্ট',
                  ],
            onTap: () => _selectPlan(
              'monthly',
              isPersonal ? 'মাসিক প্যাকেজ' : 'বিজনেস মাসিক প্যাকেজ',
            ),
          ),
          const SizedBox(height: 12),
          _planCard(
            cardBg: cardBg,
            borderCol: borderCol,
            mutedCol: mutedCol,
            title: isPersonal ? 'বাৎসরিক প্যাকেজ' : 'বিজনেস বাৎসরিক প্যাকেজ',
            price: isPersonal ? '৳৯৯৯ / বছর' : '৳২,৯৯৯ / বছর',
            badge: 'সর্বোচ্চ সাশ্রয়',
            accent: const Color(0xFFEA580C),
            isActive: _activePlan == 'yearly',
            perks: isPersonal
                ? const [
                    'বছরজুড়ে ক্যাশব্যাক ওয়ালেট উত্তোলন সুবিধা',
                    '২ মাস ফ্রি সাশ্রয় ও প্রিমিয়াম রেফারেল বোনাস',
                    'অগ্রাধিকার কাস্টমার সাপোর্ট ও স্পেশাল অফার',
                  ]
                : const [
                    'বছরজুড়ে আনলিমিটেড অনলাইন পণ্য বিক্রি ও অর্ডার ম্যানেজমেন্ট',
                    'রেফারেল নেটওয়ার্ক থেকে বোনাসসহ অতিরিক্ত আয়ের সুযোগ',
                    '২ মাস ফ্রি সাশ্রয় ও প্রিয়ডিল মার্কেটপ্লেসে প্রমোশনাল বুস্ট',
                  ],
            onTap: () => _selectPlan(
              'yearly',
              isPersonal ? 'বাৎসরিক প্যাকেজ' : 'বিজনেস বাৎসরিক প্যাকেজ',
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCard({
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
    required String title,
    required String price,
    required String badge,
    required Color accent,
    required bool isActive,
    required List<String> perks,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isActive ? PartnerTheme.primaryEmerald : borderCol,
          width: isActive ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: (isActive ? PartnerTheme.primaryEmerald : accent)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isActive ? 'সক্রিয়' : badge,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isActive ? PartnerTheme.primaryEmerald : accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            price,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 10),
          ...perks.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: PartnerTheme.primaryEmerald,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p,
                      style: TextStyle(fontSize: 12.5, color: mutedCol),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isActive ? null : onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
              ),
              child: Text(
                isActive ? 'চালু আছে' : 'প্যাকেজ চালু করুন',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 0. PERSONAL WALLET STORE (ক্যাশব্যাক ও রেফারেল কমিশন ওয়ালেট)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalWalletStore {
  static const String _entriesKey = 'personal_wallet_entries_v1';

  static List<Map<String, dynamic>> _defaultEntries() => [
    {
      'id': 'WLT-101',
      'type': 'referral', // 'cashback' or 'referral'
      'title': 'রেফারেল কমিশন — রাফি আহমেদ (১ম জেনারেশন)',
      'source': 'রাফি আহমেদ',
      'generation': 1,
      'purchaseAmount': 4500.0,
      'commissionRate': 3.0,
      'amount': 135.0,
      'date': 'আজ',
    },
    {
      'id': 'WLT-102',
      'type': 'cashback',
      'title': 'কেনাকাটার ক্যাশব্যাক — প্রিয়ডিল সুপার শপ',
      'source': 'নিজস্ব ক্রয় (৳২,২০০)',
      'generation': 0,
      'purchaseAmount': 2200.0,
      'commissionRate': 2.0,
      'amount': 44.0,
      'date': 'গতকাল',
    },
    {
      'id': 'WLT-103',
      'type': 'referral',
      'title': 'রেফারেল কমিশন — তানিয়া ইসলাম (২য় জেনারেশন)',
      'source': 'তানিয়া ইসলাম',
      'generation': 2,
      'purchaseAmount': 3000.0,
      'commissionRate': 1.5,
      'amount': 45.0,
      'date': '২ দিন আগে',
    },
    {
      'id': 'WLT-104',
      'type': 'referral',
      'title': 'রেফারেল কমিশন — সজীব হাসান (৩য় জেনারেশন)',
      'source': 'সজীব হাসান',
      'generation': 3,
      'purchaseAmount': 2500.0,
      'commissionRate': 1.0,
      'amount': 25.0,
      'date': '৪ দিন আগে',
    },
  ];

  static Future<List<Map<String, dynamic>>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_entriesKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    final defaults = _defaultEntries();
    await save(defaults);
    return defaults;
  }

  static Future<void> save(List<Map<String, dynamic>> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_entriesKey, jsonEncode(list));
    } catch (_) {}
  }

  static Future<void> addCashback({
    required String shopName,
    required String productName,
    required double purchaseAmount,
    double ratePct = 2.0,
  }) async {
    final list = await load();
    final cashback = (purchaseAmount * ratePct / 100.0);
    final now = DateTime.now();
    list.insert(0, {
      'id': 'WLT-${now.millisecondsSinceEpoch.toString().substring(8)}',
      'type': 'cashback',
      'title': 'ক্যাশব্যাক — $productName ($shopName)',
      'source':
          'নিজস্ব ক্রয় (${PartnerFinanceService.formatTaka(purchaseAmount)})',
      'generation': 0,
      'purchaseAmount': purchaseAmount,
      'commissionRate': ratePct,
      'amount': cashback,
      'date':
          '${PartnerFinanceService.toBn(now.day)}/${PartnerFinanceService.toBn(now.month)}/${PartnerFinanceService.toBn(now.year)}',
    });
    await save(list);
  }

  static Future<Map<String, dynamic>> addWithdraw({
    required String method,
    required String accountNumber,
    required double amount,
  }) async {
    final list = await load();
    final now = DateTime.now();
    final entry = <String, dynamic>{
      'id': 'WDR-${now.millisecondsSinceEpoch.toString().substring(7)}',
      'type': 'withdraw',
      'status': 'পেন্ডিং',
      'title': 'উত্তোলন — $method ($accountNumber)',
      'source': method,
      'accountNumber': accountNumber,
      'generation': 0,
      'purchaseAmount': amount,
      'commissionRate': 0.0,
      'amount': amount,
      'date':
          '${PartnerFinanceService.toBn(now.day)}/${PartnerFinanceService.toBn(now.month)}/${PartnerFinanceService.toBn(now.year)}',
    };
    list.insert(0, entry);
    await save(list);
    return entry;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 1. PERSONAL SHOPPING SCREEN (শপিং — বিভাগ/জেলা ফিল্টার + অর্ডার ও ট্র্যাকিং)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalShoppingScreen extends StatefulWidget {
  final String initialQuery;
  final int initialTab;

  const PersonalShoppingScreen({
    super.key,
    this.initialQuery = '',
    this.initialTab = 0,
  });

  @override
  State<PersonalShoppingScreen> createState() => _PersonalShoppingScreenState();
}

class _PersonalShoppingScreenState extends State<PersonalShoppingScreen> {
  static const String _ordersPrefKey = 'personal_shopping_orders_v1';

  late final TextEditingController _searchCtrl;
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  int _activeTab = 0; // 0 = শপিং ও দোকান, 1 = আমার অর্ডার ও ট্র্যাকিং
  String _searchQuery = '';
  String _selectedShop = 'সব দোকান';
  String _selectedCategory = 'সব';
  String _viewMode = 'products'; // 'products' = সব পণ্য, 'shops' = দোকানসমূহ
  String _orderDateFilter = 'all'; // all, day, week, month, year, custom
  DateTimeRange? _orderCustomRange;
  bool _showOrderSearch = false;
  String _orderSearchQuery = '';
  final TextEditingController _orderSearchCtrl = TextEditingController();
  List<Map<String, dynamic>> _orders = [];

  bool _matchesOrderSearch(Map<String, dynamic> o) {
    final q = _orderSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay =
        '${o['id'] ?? ''} ${o['txId'] ?? ''} ${o['product'] ?? ''} ${o['shop'] ?? ''} ${o['date'] ?? ''}'
            .toLowerCase();
    return hay.contains(q);
  }

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _searchQuery = widget.initialQuery;
    _searchCtrl = TextEditingController(text: widget.initialQuery);
    AppLocationStore.load();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ordRaw = prefs.getString(_ordersPrefKey);
      if (ordRaw != null && ordRaw.isNotEmpty) {
        final decoded = jsonDecode(ordRaw);
        if (decoded is List) {
          _orders = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _saveOrders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_ordersPrefKey, jsonEncode(_orders));
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ভয়েস সার্চ চালু করা যায়নি — মাইক্রোফোন অনুমতি যাচাই করুন',
            ),
          ),
        );
        return;
      }
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _searchQuery = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  void _openDynamicCategoryPickerSheet({
    required List<String> shopCategories,
    required List<String> productCategories,
  }) {
    String q = '';
    String tempMode = _viewMode;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final borderCol = isDark
              ? const Color(0xFF23304A)
              : const Color(0xFFE6EBF4);
          final qLow = q.trim().toLowerCase();
          final sourceList = tempMode == 'shops'
              ? shopCategories
              : productCategories;
          final matchedCats = sourceList
              .where((c) => qLow.isEmpty || c.toLowerCase().contains(qLow))
              .toList();
          return FractionallySizedBox(
            heightFactor: 0.78,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.category_outlined,
                        color: PartnerTheme.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'ক্যাটাগরি নির্বাচন করুন',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // দোকান | পণ্য সিলেক্টর
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF151E32)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setSheet(() => tempMode = 'shops'),
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: tempMode == 'shops'
                                    ? PartnerTheme.primaryBlue
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.storefront_rounded,
                                    size: 16,
                                    color: tempMode == 'shops'
                                        ? Colors.white
                                        : PartnerTheme.primaryBlue,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'দোকান',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: tempMode == 'shops'
                                          ? Colors.white
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () => setSheet(() => tempMode = 'products'),
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: tempMode == 'products'
                                    ? PartnerTheme.primaryBlue
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.shopping_bag_outlined,
                                    size: 16,
                                    color: tempMode == 'products'
                                        ? Colors.white
                                        : PartnerTheme.primaryBlue,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'পণ্য',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: tempMode == 'products'
                                          ? Colors.white
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // ক্যাটাগরি সার্চবার
                  TextField(
                    onChanged: (v) => setSheet(() => q = v),
                    decoration: InputDecoration(
                      hintText: tempMode == 'shops'
                          ? 'দোকানের ক্যাটাগরি খুঁজুন...'
                          : 'পণ্যের ক্যাটাগরি খুঁজুন...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tempMode == 'shops'
                        ? 'দোকানের ক্যাটাগরি'
                        : 'পণ্যের ক্যাটাগরি',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: matchedCats.isEmpty
                        ? const Center(
                            child: Text(
                              'কোনো ক্যাটাগরি পাওয়া যায়নি',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: matchedCats.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final c = matchedCats[i];
                              final sel =
                                  tempMode == _viewMode &&
                                  c == _selectedCategory;
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  tempMode == 'shops'
                                      ? Icons.storefront_outlined
                                      : Icons.inventory_2_outlined,
                                  size: 18,
                                  color: sel
                                      ? PartnerTheme.primaryBlue
                                      : Colors.grey,
                                ),
                                title: Text(
                                  c,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: sel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: sel
                                        ? PartnerTheme.primaryBlue
                                        : null,
                                  ),
                                ),
                                trailing: sel
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: PartnerTheme.primaryBlue,
                                        size: 20,
                                      )
                                    : null,
                                onTap: () {
                                  setState(() {
                                    _viewMode = tempMode;
                                    _selectedCategory = c;
                                  });
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleOrderResult(
    Map<String, dynamic> res, {
    required String fallbackProductName,
    required double fallbackPrice,
    required String shopName,
  }) async {
    final now = DateTime.now();
    final ts = now.millisecondsSinceEpoch;
    final orderId = 'PD-${ts.toString().substring(7)}';
    final txId = 'TXN-SHP-${(ts % 1000000).toString().padLeft(6, '0')}';
    final subtotal = (res['subtotal'] as num?)?.toDouble() ?? fallbackPrice;
    final deliveryCharge = (res['deliveryCharge'] as num?)?.toDouble() ?? 0.0;
    final total =
        (res['total'] as num?)?.toDouble() ?? (subtotal + deliveryCharge);
    final cashback = (res['cashback'] as num?)?.toDouble() ?? (subtotal * 0.02);
    final summaryTitle = (res['productSummary'] ?? fallbackProductName)
        .toString();
    final payMethod = (res['paymentMethod'] ?? 'ক্যাশ অন ডেলিভারি').toString();
    final customerName = (res['customerName'] ?? '').toString();
    final customerPhone = (res['phone'] ?? '').toString();
    final customerAddress = (res['address'] ?? '').toString();
    final locLabel = AppLocationStore.shortLabel;
    final dateStr = PartnerFinanceService.formatBnDate(now);
    setState(() {
      _orders.insert(0, {
        'id': orderId,
        'txId': txId,
        'product': summaryTitle,
        'shop': shopName,
        'subtotal': subtotal,
        'deliveryCharge': deliveryCharge,
        'price': subtotal,
        'total': total,
        'cashback': cashback,
        'paymentMethod': payMethod,
        'customerName': customerName,
        'phone': customerPhone,
        'address': customerAddress,
        'location': locLabel,
        'step': 0,
        'rawDateIso': now.toIso8601String(),
        'date': dateStr,
      });
      _activeTab = 1;
    });
    await _saveOrders();
    await PersonalWalletStore.addCashback(
      shopName: shopName,
      productName: summaryTitle,
      purchaseAmount: subtotal,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'অর্ডার ($orderId • $txId) সফল! ওয়ালেটে ${PartnerFinanceService.formatTaka(cashback)} ক্যাশব্যাক যুক্ত হয়েছে।',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
    await _showTransactionVoucherDialog(
      context,
      title: 'অর্ডার কনফার্ম ভাউচার',
      txId: txId,
      amount: total,
      rows: [
        ('অর্ডার আইডি', orderId),
        ('পণ্য', summaryTitle),
        ('দোকান', shopName),
        ('পণ্যের ক্রয়মূল্য', PartnerFinanceService.formatTaka(subtotal)),
        (
          'ডেলিভারি চার্জ',
          deliveryCharge == 0
              ? 'ফ্রি'
              : PartnerFinanceService.formatTaka(deliveryCharge),
        ),
        ('ওয়ালেট ক্যাশব্যাক', PartnerFinanceService.formatTaka(cashback)),
        ('পেমেন্ট পদ্ধতি', payMethod),
        if (customerName.isNotEmpty) ('গ্রাহক', customerName),
        if (customerPhone.isNotEmpty) ('মোবাইল', customerPhone),
        if (customerAddress.isNotEmpty) ('ঠিকানা', customerAddress),
        ('তারিখ', dateStr),
        ('স্ট্যাটাস', 'অর্ডার গৃহীত'),
      ],
    );
  }

  Future<void> _openCartCheckout(
    String shopName,
    List<BusinessProduct> catalog,
  ) async {
    final cartItems = _PersonalCartStore.items.value;
    if (cartItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('আপনার কার্টে এখনো কোনো পণ্য নেই'),
        ),
      );
      return;
    }
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _PersonalOrderConfirmPage(
          initialProduct: cartItems.first.product,
          initialCart: cartItems,
          shopName: shopName,
          catalogProducts: catalog,
        ),
      ),
    );
    if (res == null || !mounted) return;
    await _handleOrderResult(
      res,
      fallbackProductName: cartItems.first.product.name,
      fallbackPrice: cartItems.first.product.sellPrice,
      shopName: shopName,
    );
  }

  Future<void> _openProductDetail(
    BusinessProduct p,
    String shopName,
    List<BusinessProduct> catalog,
  ) async {
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _PersonalProductDetailPage(
          product: p,
          shopName: shopName,
          catalogProducts: catalog,
        ),
      ),
    );
    if (res == null || !mounted) return;
    await _handleOrderResult(
      res,
      fallbackProductName: p.name,
      fallbackPrice: p.sellPrice,
      shopName: shopName,
    );
  }

  bool _matchesOrderDate(Map<String, dynamic> o) {
    if (_orderDateFilter == 'all') return true;
    final raw = (o['rawDateIso'] ?? o['createdAt'] ?? o['date'] ?? '')
        .toString();
    final dt = DateTime.tryParse(raw);
    if (dt == null) return true;
    final now = DateTime.now();
    if (_orderDateFilter == 'day') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }
    if (_orderDateFilter == 'week') {
      final weekAgo = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 6));
      return !dt.isBefore(weekAgo);
    }
    if (_orderDateFilter == 'month') {
      return dt.year == now.year && dt.month == now.month;
    }
    if (_orderDateFilter == 'year') {
      return dt.year == now.year;
    }
    if (_orderDateFilter == 'custom' && _orderCustomRange != null) {
      final start = DateTime(
        _orderCustomRange!.start.year,
        _orderCustomRange!.start.month,
        _orderCustomRange!.start.day,
      );
      final end = DateTime(
        _orderCustomRange!.end.year,
        _orderCustomRange!.end.month,
        _orderCustomRange!.end.day,
        23,
        59,
        59,
      );
      return !dt.isBefore(start) && !dt.isAfter(end);
    }
    return true;
  }

  Future<void> _pickOrderCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          _orderCustomRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
      helpText: 'তারিখ নির্বাচন করুন',
      saveText: 'প্রয়োগ করুন',
    );
    if (picked != null && mounted) {
      setState(() {
        _orderCustomRange = picked;
        _orderDateFilter = 'custom';
      });
    }
  }

  Widget _buildOrdersTab({
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
  }) {
    const steps = ['অর্ডার গৃহীত', 'প্যাকিং', 'ডেলিভারির পথে', 'ডেলিভারড'];

    final dateFilteredOrders = _orders
        .where((o) => _matchesOrderDate(o) && _matchesOrderSearch(o))
        .toList();
    final pendingCount = dateFilteredOrders.where((o) {
      final step = (o['step'] as num?)?.toInt() ?? 0;
      return step == 0;
    }).length;
    final processingCount = dateFilteredOrders.where((o) {
      final step = (o['step'] as num?)?.toInt() ?? 0;
      return step == 1 || step == 2;
    }).length;
    final completedCount = dateFilteredOrders.where((o) {
      final step = (o['step'] as num?)?.toInt() ?? 0;
      return step >= 3;
    }).length;
    // মোট শপিং = শুধুমাত্র পণ্যের ক্রয়মূল্য (ডেলিভারি বা সার্ভিস চার্জ বাদে)
    final totalShoppingAmount = dateFilteredOrders.fold<double>(
      0.0,
      (s, o) =>
          s +
          ((o['subtotal'] as num?)?.toDouble() ??
              (o['price'] as num?)?.toDouble() ??
              (o['total'] as num?)?.toDouble() ??
              0.0),
    );

    final headerBlock = Column(
      children: [
        // Top Date Filter Bar (সব | দিন | মাস | বছর | কাস্টম) + Search Icon
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final f in const [
                            ('all', 'সব'),
                            ('day', 'দিন'),
                            ('month', 'মাস'),
                            ('year', 'বছর'),
                            ('custom', 'কাস্টম'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  f.$2,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: _orderDateFilter == f.$1
                                        ? Colors.white
                                        : null,
                                  ),
                                ),
                                selected: _orderDateFilter == f.$1,
                                selectedColor: PartnerTheme.primaryBlue,
                                onSelected: (_) {
                                  if (f.$1 == 'custom') {
                                    _pickOrderCustomRange();
                                  } else {
                                    setState(() => _orderDateFilter = f.$1);
                                  }
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => setState(() {
                      _showOrderSearch = !_showOrderSearch;
                      if (!_showOrderSearch) {
                        _orderSearchCtrl.clear();
                        _orderSearchQuery = '';
                      }
                    }),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _showOrderSearch || _orderSearchQuery.isNotEmpty
                            ? PartnerTheme.primaryBlue
                            : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _showOrderSearch || _orderSearchQuery.isNotEmpty
                              ? PartnerTheme.primaryBlue
                              : borderCol,
                        ),
                      ),
                      child: Icon(
                        _showOrderSearch
                            ? Icons.close_rounded
                            : Icons.search_rounded,
                        size: 19,
                        color: _showOrderSearch || _orderSearchQuery.isNotEmpty
                            ? Colors.white
                            : PartnerTheme.primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
              if (_showOrderSearch) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _orderSearchCtrl,
                  autofocus: true,
                  onChanged: (v) => setState(() => _orderSearchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'পণ্য, দোকান বা ট্রানজেকশন আইডি খুঁজুন...',
                    hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: _orderSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 17),
                            onPressed: () {
                              _orderSearchCtrl.clear();
                              setState(() => _orderSearchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: borderCol),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        // মোট শপিং অ্যামাউন্ট কার্ড
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.shopping_bag_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'মোট শপিং',
                        style: TextStyle(
                          color: Color(0xFFDBEAFE),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        PartnerFinanceService.formatTaka(totalShoppingAmount),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${PartnerFinanceService.toBn(dateFilteredOrders.length)}টি অর্ডার',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        // 3-Box Order Tracking Status Dashboard (পেন্ডিং | প্রসেসিং | সম্পন্ন)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
          child: Row(
            children: [
              for (final stat in [
                (
                  label: 'পেন্ডিং',
                  count: pendingCount,
                  color: const Color(0xFFD97706),
                  icon: Icons.hourglass_top_rounded,
                ),
                (
                  label: 'প্রসেসিং',
                  count: processingCount,
                  color: PartnerTheme.primaryBlue,
                  icon: Icons.local_shipping_outlined,
                ),
                (
                  label: 'সম্পন্ন',
                  count: completedCount,
                  color: PartnerTheme.primaryEmerald,
                  icon: Icons.check_circle_outline_rounded,
                ),
              ]) ...[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: stat.color.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: stat.color.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(stat.icon, size: 17, color: stat.color),
                        const SizedBox(height: 3),
                        Text(
                          PartnerFinanceService.toBn(stat.count),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: stat.color,
                          ),
                        ),
                        Text(
                          stat.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: mutedCol,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (stat.label != 'সম্পন্ন') const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );

    if (dateFilteredOrders.isEmpty) {
      return Column(
        children: [
          headerBlock,
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 46,
                      color: mutedCol.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'এই সময়কালে কোনো অর্ডার নেই',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'যেকোনো সেবা বা পণ্য অর্ডার করলে তার পেন্ডিং, প্রসেসিং ও সম্পন্ন স্ট্যাটাস এখানে ট্র্যাক করতে পারবেন',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: mutedCol),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        headerBlock,
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
            itemCount: dateFilteredOrders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final o = dateFilteredOrders[i];
              final step = (o['step'] as num?)?.toInt() ?? 0;
              final price = (o['price'] as num?)?.toDouble() ?? 0;
              final orderId = o['id']?.toString() ?? 'ORD-0001';
              final txId = (o['txId']?.toString().isNotEmpty == true)
                  ? o['txId'].toString()
                  : 'TXN-SHP-${orderId.replaceAll(RegExp(r'\D'), '').padLeft(6, '0')}';
              return Container(
                padding: const EdgeInsets.all(14),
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: PartnerTheme.primaryBlue.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            orderId,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          o['date']?.toString() ?? '',
                          style: TextStyle(fontSize: 11, color: mutedCol),
                        ),
                        const Spacer(),
                        Text(
                          PartnerFinanceService.formatTaka(price),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.primaryEmerald,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'TXN ID: $txId',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF4F46E5),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => _showTransactionVoucherDialog(
                            context,
                            title: 'শপিং অর্ডার ভাউচার',
                            txId: txId,
                            amount: price,
                            rows: [
                              ('অর্ডার আইডি', orderId),
                              ('পণ্য', o['product']?.toString() ?? '-'),
                              ('দোকান', o['shop']?.toString() ?? '-'),
                              ('লোকেশন', o['location']?.toString() ?? 'সারা দেশ'),
                              ('তারিখ', o['date']?.toString() ?? '-'),
                              ('স্ট্যাটাস', steps[step.clamp(0, steps.length - 1)]),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.receipt_long_rounded,
                                  size: 13,
                                  color: PartnerTheme.primaryBlue,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'ভাউচার',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      o['product']?.toString() ?? '',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${o['shop'] ?? ''} • ${o['location'] ?? 'সব বিভাগ'}',
                      style: TextStyle(fontSize: 11.5, color: mutedCol),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: List.generate(steps.length, (idx) {
                        final done = idx <= step;
                        return Expanded(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 3,
                                      color: idx == 0
                                          ? Colors.transparent
                                          : (done
                                                ? PartnerTheme.primaryEmerald
                                                : borderCol),
                                    ),
                                  ),
                                  Container(
                                    width: 16,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: done
                                          ? PartnerTheme.primaryEmerald
                                          : borderCol,
                                      shape: BoxShape.circle,
                                    ),
                                    child: done
                                        ? const Icon(
                                            Icons.check_rounded,
                                            size: 11,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                  Expanded(
                                    child: Container(
                                      height: 3,
                                      color: idx == steps.length - 1
                                          ? Colors.transparent
                                          : (idx < step
                                                ? PartnerTheme.primaryEmerald
                                                : borderCol),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                steps[idx],
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: done
                                      ? FontWeight.w600
                                      : FontWeight.w600,
                                  color: done
                                      ? PartnerTheme.primaryEmerald
                                      : mutedCol,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: AppLocationStore.notifier,
      builder: (context, loc, _) => _buildContent(context, loc),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ({String division, String district, String upazila}) loc,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final shopLocations = <String, String>{};
    final shopCategories = <String, String>{};
    for (final o in PartnerFinanceService.outlets) {
      final n = o.name.trim();
      if (n.isNotEmpty) {
        shopLocations[n] = o.location;
        shopCategories[n] = o.categoryName;
      }
    }
    final activeName = PartnerFinanceService.activeOutletName.trim();
    if (activeName.isNotEmpty && !shopLocations.containsKey(activeName)) {
      shopLocations[activeName] = '';
      shopCategories[activeName] = '';
    }

    final allShopNames = shopLocations.keys.toList();
    final locationMatchedShops = allShopNames.where((name) {
      if (AppLocationStore.isNationwide) return true;
      final shopLoc = shopLocations[name] ?? '';
      return AppLocationStore.matchesLocation('$name $shopLoc');
    }).toList();

    final liveProducts = PartnerFinanceService.products
        .where((p) => p.isActive)
        .toList();
    final allProducts = liveProducts.isNotEmpty
        ? liveProducts
        : <BusinessProduct>[
            BusinessProduct(
              id: 'DEMO-PRD-001',
              name: 'প্রিমিয়াম কটন টি-শার্ট (ডেমো)',
              sku: 'DEMO-001',
              category: 'গার্মেন্টস',
              unit: 'পিস',
              stock: 25,
              buyPrice: 320,
              sellPrice: 450,
              brand: 'PriyoDeal',
            ),
          ];
    final productCategories = <String>[
      'সব',
      ...{
        'নিত্যপ্রয়োজনীয়',
        'গার্মেন্টস',
        'ইলেকট্রনিক্স',
        'বেবি শপ',
        'কসমেটিকস',
        ...allProducts.map((p) => p.category),
      }.where((c) => c.trim().isNotEmpty),
    ];
    final businessCatList = <String>[
      'সব',
      ...{
        ...BusinessCategoryService.cached.map((c) => c.name(bn: true)),
        ...shopCategories.values,
        'মুদি ও সুপারশপ',
        'ফার্মেসি ও ওষুধ',
        'ইলেকট্রনিক্স শপ',
        'গার্মেন্টস ও ফ্যাশন',
        'রেস্টুরেন্ট ও খাবার',
        'কসমেটিকস শপ',
        'মোবাইল ও সার্ভিসিং',
        'হার্ডওয়্যার ও ইলেকট্রিক',
      }.where((c) => c.trim().isNotEmpty),
    ];
    final q = _searchQuery.trim().toLowerCase();
    final filteredShops = locationMatchedShops.where((name) {
      final shopLoc = shopLocations[name] ?? '';
      final shopCat = shopCategories[name] ?? '';
      if (_selectedCategory != 'সব') {
        final catLow = _selectedCategory.toLowerCase();
        if (!shopCat.toLowerCase().contains(catLow) &&
            !name.toLowerCase().contains(catLow)) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      return name.toLowerCase().contains(q) ||
          shopLoc.toLowerCase().contains(q) ||
          shopCat.toLowerCase().contains(q);
    }).toList();

    final filtered = allProducts.where((p) {
      if (!AppLocationStore.isNationwide && locationMatchedShops.isEmpty) {
        final productText =
            '${p.name} ${p.brand} ${p.category} ${p.supplierName}';
        if (!AppLocationStore.matchesLocation(productText)) {
          return false;
        }
      }
      if (_selectedCategory != 'সব') {
        final catLow = _selectedCategory.toLowerCase();
        if (!p.category.toLowerCase().contains(catLow) &&
            !p.name.toLowerCase().contains(catLow)) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hit =
            p.name.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q) ||
            p.brand.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList();

    final displayShop = _selectedShop == 'সব দোকান'
        ? PartnerFinanceService.activeOutletName
        : _selectedShop;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'শপিং ও দোকান',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          ValueListenableBuilder<List<({BusinessProduct product, int qty})>>(
            valueListenable: _PersonalCartStore.items,
            builder: (_, cartItems, _) {
              final count = cartItems.fold<int>(0, (s, e) => s + e.qty);
              return IconButton(
                tooltip: 'কার্ট',
                onPressed: () => _openCartCheckout(displayShop, allProducts),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.shopping_cart_outlined, size: 22),
                    if (count > 0)
                      Positioned(
                        right: -5,
                        top: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: PartnerTheme.dangerRose,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          child: Text(
                            PartnerFinanceService.toBnDigits(count),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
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
          AppLocationStore.compactButton(context),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // Top 2-tab switcher: শপিং ও দোকান | আমার অর্ডার ও ট্র্যাকিং
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF151E32)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeTab = 0),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _activeTab == 0
                              ? PartnerTheme.primaryBlue
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'শপিং ও দোকান',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _activeTab == 0 ? Colors.white : mutedCol,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeTab = 1),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _activeTab == 1
                              ? PartnerTheme.primaryBlue
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'অর্ডার ও ট্র্যাকিং (${PartnerFinanceService.toBn(_orders.length)})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _activeTab == 1 ? Colors.white : mutedCol,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_activeTab == 1)
            Expanded(
              child: _buildOrdersTab(
                cardBg: cardBg,
                borderCol: borderCol,
                mutedCol: mutedCol,
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _searchQuery = v),
                          decoration: InputDecoration(
                            hintText: 'দোকান বা পণ্য খুঁজুন...',
                            hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 20,
                            ),
                            suffixIcon: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_searchQuery.isNotEmpty)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 17,
                                    ),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  ),
                                IconButton(
                                  tooltip: 'ভয়েস সার্চ',
                                  icon: Icon(
                                    _isListening
                                        ? Icons.mic_rounded
                                        : Icons.mic_none_rounded,
                                    size: 20,
                                    color: _isListening
                                        ? PartnerTheme.dangerRose
                                        : PartnerTheme.primaryBlue,
                                  ),
                                  onPressed: _toggleVoiceSearch,
                                ),
                              ],
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: cardBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: borderCol),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: borderCol),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // সার্চবারের পাশে: ক্যাটাগরি বাটন (ভিতরে দোকান/পণ্য নির্বাচন + সার্চবার)
                      InkWell(
                        onTap: () => _openDynamicCategoryPickerSheet(
                          shopCategories: businessCatList,
                          productCategories: productCategories,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          decoration: BoxDecoration(
                            color: PartnerTheme.primaryBlue,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _viewMode == 'shops'
                                    ? Icons.storefront_rounded
                                    : Icons.shopping_bag_outlined,
                                size: 15,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _viewMode == 'shops' ? 'দোকান' : 'পণ্য',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 17,
                                color: Colors.white,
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
            Expanded(
              child: _viewMode == 'shops'
                  ? (filteredShops.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.storefront_outlined,
                                    size: 46,
                                    color: mutedCol.withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '${AppLocationStore.shortLabel} এলাকায় কোনো দোকান পাওয়া যায়নি',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: mutedCol,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (!AppLocationStore.isNationwide) ...[
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: () => AppLocationStore.save(
                                        'সব বিভাগ',
                                        'সব জেলা',
                                        'সব উপজেলা',
                                      ),
                                      icon: const Icon(
                                        Icons.public_rounded,
                                        size: 17,
                                      ),
                                      label: const Text(
                                        'সারা দেশের দোকান দেখুন',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                            itemCount: filteredShops.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final shopName = filteredShops[idx];
                              final shopLoc = shopLocations[shopName] ?? '';
                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => setState(() {
                                  _selectedShop = shopName;
                                  _viewMode = 'products';
                                }),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: borderCol),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: PartnerTheme
                                            .primaryBlue
                                            .withValues(alpha: 0.12),
                                        child: const Icon(
                                          Icons.storefront_rounded,
                                          color: PartnerTheme.primaryBlue,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              shopName,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              shopLoc.isNotEmpty
                                                  ? '$shopLoc • পণ্য দেখতে ট্যাপ করুন'
                                                  : 'এই দোকানের সকল পণ্য দেখতে ট্যাপ করুন',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: mutedCol,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: mutedCol,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ))
                  : (filtered.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.shopping_bag_outlined,
                                  size: 44,
                                  color: mutedCol.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  AppLocationStore.isNationwide
                                      ? 'এখনো কোনো অনলাইন পণ্য যুক্ত হয়নি'
                                      : '${AppLocationStore.shortLabel} এলাকায় কোনো পণ্য পাওয়া যায়নি',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: mutedCol,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (!AppLocationStore.isNationwide) ...[
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: () => AppLocationStore.save(
                                      'সব বিভাগ',
                                      'সব জেলা',
                                      'সব উপজেলা',
                                    ),
                                    icon: const Icon(
                                      Icons.public_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('সারা দেশের পণ্য দেখুন'),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                  childAspectRatio: 0.64,
                                ),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final p = filtered[i];
                              final imgPath =
                                  (p.imageAsset != null &&
                                      p.imageAsset!.isNotEmpty)
                                  ? p.imageAsset!
                                  : PartnerFinanceService.defaultImageForProduct(
                                      p.name,
                                      p.category,
                                    );
                              return InkWell(
                                onTap: () => _openProductDetail(
                                  p,
                                  displayShop,
                                  allProducts,
                                ),
                                borderRadius: BorderRadius.circular(13),
                                child: Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(color: borderCol),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          child: SizedBox(
                                            width: double.infinity,
                                            child: ProductImageThumb(
                                              imagePath: imgPath,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        p.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        PartnerFinanceService.formatTaka(
                                          p.sellPrice,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: PartnerTheme.primaryBlue,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: PartnerTheme.primaryEmerald
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(p.sellPrice * 0.02)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                PartnerTheme.primaryEmerald,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          )),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. PERSONAL DOCTOR APPOINTMENT SCREEN (ডাক্তার সিরিয়াল বুকিং)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalDoctorBookingScreen extends StatefulWidget {
  const PersonalDoctorBookingScreen({super.key});

  @override
  State<PersonalDoctorBookingScreen> createState() =>
      _PersonalDoctorBookingScreenState();
}

class _PersonalDoctorBookingScreenState
    extends State<PersonalDoctorBookingScreen> {
  static const String _bookingsKey = 'personal_doctor_bookings_v1';

  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  int _activeTab = 0; // 0 = ডাক্তার খুঁজুন, 1 = আমার বুকিং / সিরিয়াল
  String _searchQuery = '';
  String _selectedSpecialty = 'সব';
  List<Map<String, dynamic>> _bookings = [];
  String _bookingDateFilter = 'all'; // all | day | month | year | custom
  DateTimeRange? _bookingCustomRange;
  bool _showBookingSearch = false;
  String _bookingSearchQuery = '';
  final TextEditingController _bookingSearchCtrl = TextEditingController();

  bool _matchesBookingSearch(Map<String, dynamic> b) {
    final q = _bookingSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay =
        '${b['doctorName'] ?? ''} ${b['patientName'] ?? ''} ${b['chamber'] ?? ''} ${b['specialty'] ?? ''} ${b['date'] ?? ''} ${b['serial'] ?? ''}'
            .toLowerCase();
    return hay.contains(q);
  }

  bool _matchesBookingDate(Map<String, dynamic> b) {
    if (_bookingDateFilter == 'all') return true;
    final raw = (b['createdAt'] ?? b['date'] ?? '').toString();
    final dt = DateTime.tryParse(raw) ?? DateTime.now();
    final now = DateTime.now();
    switch (_bookingDateFilter) {
      case 'day':
        return dt.year == now.year &&
            dt.month == now.month &&
            dt.day == now.day;
      case 'month':
        return dt.year == now.year && dt.month == now.month;
      case 'year':
        return dt.year == now.year;
      case 'custom':
        if (_bookingCustomRange == null) return true;
        final s = DateTime(
          _bookingCustomRange!.start.year,
          _bookingCustomRange!.start.month,
          _bookingCustomRange!.start.day,
        );
        final e = DateTime(
          _bookingCustomRange!.end.year,
          _bookingCustomRange!.end.month,
          _bookingCustomRange!.end.day,
          23,
          59,
          59,
          999,
        );
        return !dt.isBefore(s) && !dt.isAfter(e);
      default:
        return true;
    }
  }

  Future<void> _pickBookingCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange:
          _bookingCustomRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      confirmText: 'প্রয়োগ করুন',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() {
        _bookingCustomRange = picked;
        _bookingDateFilter = 'custom';
      });
    }
  }

  static const List<String> _allSpecialties = [
    'সব',
    'মেডিসিন বিশেষজ্ঞ',
    'শিশু ও নবজাতক বিশেষজ্ঞ',
    'হৃদরোগ বিশেষজ্ঞ',
    'গাইনি ও প্রসূতি বিশেষজ্ঞ',
    'চর্ম ও এলার্জি বিশেষজ্ঞ',
    'অর্থোপেডিক ও হাড় বিশেষজ্ঞ',
    'নাক-কান-গলা (ENT) বিশেষজ্ঞ',
    'চক্ষু বিশেষজ্ঞ',
    'দন্ত (ডেন্টাল) বিশেষজ্ঞ',
    'নিউরোলজি / স্নায়ুরোগ বিশেষজ্ঞ',
    'মানসিক স্বাস্থ্য বিশেষজ্ঞ',
  ];

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    final available = await _speech.initialize();
    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ভয়েস সার্চ চালু করা যায়নি')),
        );
      }
      return;
    }
    if (mounted) setState(() => _isListening = true);
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(localeId: 'bn_BD'),
      onResult: (res) {
        if (!mounted) return;
        setState(() {
          _searchCtrl.text = res.recognizedWords;
          _searchQuery = res.recognizedWords;
          if (res.finalResult) _isListening = false;
        });
      },
    );
  }

  Future<void> _openSpecialtyFilterSheet() async {
    String q = '';
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final qLow = q.trim().toLowerCase();
          final items = qLow.isEmpty
              ? _allSpecialties
              : _allSpecialties
                    .where((s) => s.toLowerCase().contains(qLow))
                    .toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.5,
            maxChildSize: 0.92,
            expand: false,
            builder: (ctx, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'ডাক্তারের ক্যাটাগরি / বিভাগ বেছে নিন',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    autofocus: true,
                    onChanged: (v) => setSheetState(() => q = v),
                    decoration: InputDecoration(
                      hintText: 'বিভাগ খুঁজুন (মেডিসিন, শিশু, হৃদরোগ, চর্ম...)',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: PartnerTheme.primaryBlue,
                      ),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Text(
                              'কোনো বিভাগ পাওয়া যায়নি',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final sp = items[i];
                              final sel = sp == _selectedSpecialty;
                              return ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(
                                    color: sel
                                        ? PartnerTheme.primaryBlue
                                        : Colors.grey.shade300,
                                  ),
                                ),
                                tileColor: sel
                                    ? PartnerTheme.primaryBlue.withValues(
                                        alpha: 0.08,
                                      )
                                    : null,
                                leading: Icon(
                                  Icons.medical_services_outlined,
                                  color: sel
                                      ? PartnerTheme.primaryBlue
                                      : Colors.grey.shade600,
                                ),
                                title: Text(
                                  sp == 'সব' ? 'সব ডাক্তার (সকল বিভাগ)' : sp,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: sel
                                        ? FontWeight.w700
                                        : FontWeight.w700,
                                    color: sel
                                        ? PartnerTheme.primaryBlue
                                        : null,
                                  ),
                                ),
                                trailing: sel
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: PartnerTheme.primaryBlue,
                                      )
                                    : const Icon(Icons.chevron_right_rounded),
                                onTap: () => Navigator.pop(ctx, sp),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedSpecialty = picked);
    }
  }

  static const List<Map<String, String>> _doctors = [
    {
      'id': 'doc_1',
      'name': 'ডাঃ মোঃ কামরুল ইসলাম',
      'degree': 'MBBS, FCPS (Medicine), BCS (Health)',
      'specialty': 'মেডিসিন বিশেষজ্ঞ',
      'chamber': 'সিটি ডায়াগনস্টিক সেন্টার',
      'time': 'বিকাল ৫:০০ – রাত ৯:০০',
      'fee': '৭০০',
    },
    {
      'id': 'doc_2',
      'name': 'ডাঃ ফারজানা আক্তার',
      'degree': 'MBBS, DCH, FCPS (Pediatrics)',
      'specialty': 'শিশু ও নবজাতক বিশেষজ্ঞ',
      'chamber': 'মাদার অ্যান্ড চাইল্ড কেয়ার',
      'time': 'সকাল ১০:০০ – দুপুর ২:০০',
      'fee': '৮০০',
    },
    {
      'id': 'doc_3',
      'name': 'ডাঃ তানভীর আহমেদ',
      'degree': 'MBBS, MD (Cardiology), FACC',
      'specialty': 'হৃদরোগ বিশেষজ্ঞ',
      'chamber': 'হার্ট কেয়ার হসপিটাল',
      'time': 'বিকাল ৪:০০ – রাত ৮:০০',
      'fee': '১০০০',
    },
    {
      'id': 'doc_4',
      'name': 'ডাঃ নুসরাত জাহান',
      'degree': 'MBBS, FCPS (Gynae & Obs)',
      'specialty': 'গাইনি ও প্রসূতি বিশেষজ্ঞ',
      'chamber': 'প্রাইম মেডিকেল সেন্টার',
      'time': 'সন্ধ্যা ৬:০০ – রাত ৯:৩০',
      'fee': '৮০০',
    },
    {
      'id': 'doc_5',
      'name': 'ডাঃ রফিকুল আলম',
      'degree': 'MBBS, DDV (Dermatology)',
      'specialty': 'চর্ম ও এলার্জি বিশেষজ্ঞ',
      'chamber': 'স্কিন কেয়ার ক্লিনিক',
      'time': 'বিকাল ৫:০০ – রাত ৮:৩০',
      'fee': '৬০০',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  @override
  void dispose() {
    _speech.stop();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_bookingsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        if (mounted) {
          setState(() {
            _bookings = list
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList();
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_bookingsKey, jsonEncode(_bookings));
    } catch (_) {}
  }

  Future<void> _shareBookingSlip(Map<String, dynamic> b) async {
    final serialNum = PartnerFinanceService.toBn(
      (b['serial'] as num?)?.toInt() ?? 1,
    );
    final text =
        'প্রিয়ডিল ডাক্তার সিরিয়াল স্লিপ\n'
        'সিরিয়াল নম্বর: #$serialNum\n'
        'ডাক্তার: ${b['doctorName'] ?? ''}\n'
        'চেম্বার: ${b['chamber'] ?? ''}\n'
        '${(b['chamberLocation'] ?? '').toString().isNotEmpty ? 'লোকেশন: ${b['chamberLocation']}\n' : ''}'
        '${(b['chamberPhone'] ?? '').toString().isNotEmpty ? 'ফোন: ${b['chamberPhone']}\n' : ''}'
        'রোগী: ${b['patientName'] ?? ''} (${b['phone'] ?? ''})\n'
        '${((b['note'] ?? b['problem'] ?? '').toString().trim().isNotEmpty) ? 'সমস্যা / নোট: ${b['note'] ?? b['problem']}\n' : ''}'
        'তারিখ ও সময়: ${b['date'] ?? ''} • ${b['slot'] ?? ''}\n'
        'স্ট্যাটাস: ${b['status'] ?? 'বুকিং নিশ্চিত'}';
    await SharePlus.instance.share(
      ShareParams(text: text, subject: 'ডাক্তার সিরিয়াল স্লিপ #$serialNum'),
    );
  }

  Future<void> _downloadBookingSlipPdf(Map<String, dynamic> b) async {
    final serialNum = PartnerFinanceService.toBn(
      (b['serial'] as num?)?.toInt() ?? 1,
    );
    try {
      await ReportExport.sharePdf(
        title: 'ডাক্তার সিরিয়াল কনফার্মেশন স্লিপ (#$serialNum)',
        subtitle: '${b['doctorName'] ?? ''} • ${b['chamber'] ?? ''}',
        headers: const ['তথ্য', 'বিবরণ'],
        rows: [
          ['সিরিয়াল নম্বর', '#$serialNum'],
          ['ডাক্তার', '${b['doctorName'] ?? ''}'],
          ['বিভাগ', '${b['specialty'] ?? ''}'],
          ['চেম্বার', '${b['chamber'] ?? ''}'],
          if ((b['chamberLocation'] ?? '').toString().isNotEmpty)
            ['চেম্বারের লোকেশন', '${b['chamberLocation']}'],
          if ((b['chamberPhone'] ?? '').toString().isNotEmpty)
            ['চেম্বার ফোন', '${b['chamberPhone']}'],
          ['রোগীর নাম', '${b['patientName'] ?? ''}'],
          ['মোবাইল', '${b['phone'] ?? ''}'],
          if ((b['note'] ?? b['problem'] ?? '').toString().trim().isNotEmpty)
            ['সমস্যা / নোট', '${b['note'] ?? b['problem']}'],
          ['তারিখ ও সময়', '${b['date'] ?? ''} • ${b['slot'] ?? ''}'],
          ['স্ট্যাটাস', '${b['status'] ?? 'বুকিং নিশ্চিত'}'],
        ],
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('স্লিপ ডাউনলোড করা যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
  }

  Future<void> _bookDoctor(Map<String, String> doc) async {
    final res = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DoctorSerialBookingPage(doc: doc, nextSerial: _bookings.length + 1),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _bookings.insert(0, res);
        _activeTab = 1;
      });
      await _saveBookings();
      if (!mounted) return;
      final serialNum = PartnerFinanceService.toBn(
        (res['serial'] as num?)?.toInt() ?? 1,
      );
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: PartnerTheme.primaryEmerald,
                size: 52,
              ),
              const SizedBox(height: 10),
              const Text(
                'সিরিয়াল বুকিং নিশ্চিত হয়েছে!',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    const Text(
                      'আপনার সিরিয়াল নম্বর',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      '#$serialNum',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${res['doctorName'] ?? ''}\n${res['chamber'] ?? ''}\n${res['date'] ?? ''} • ${res['slot'] ?? ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ],
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _downloadBookingSlipPdf(res),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text(
                      'ডাউনলোড',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _shareBookingSlip(res),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('শেয়ার', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ঠিক আছে'),
              ),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: AppLocationStore.notifier,
      builder: (context, loc, _) => _buildDoctorContent(context),
    );
  }

  Widget _buildDoctorContent(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final q = _searchQuery.trim().toLowerCase();
    final filtered = _doctors.where((d) {
      if (!AppLocationStore.isNationwide) {
        final locText = '${d['location'] ?? ''} ${d['chamber'] ?? ''}';
        if (!AppLocationStore.matchesLocation(locText)) {
          return false;
        }
      }
      if (_selectedSpecialty != 'সব' && d['specialty'] != _selectedSpecialty) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay = '${d['name']} ${d['specialty']} ${d['chamber']}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ডাক্তার সিরিয়াল বুকিং',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          AppLocationStore.compactButton(context),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        children: [
          // Top 2-Tab Switcher: ডাক্তার খুঁজুন | আমার বুকিং / সিরিয়াল
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _activeTab = 0),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _activeTab == 0
                            ? PartnerTheme.primaryBlue
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'ডাক্তার খুঁজুন',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _activeTab == 0 ? Colors.white : null,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _activeTab = 1),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _activeTab == 1
                            ? PartnerTheme.primaryBlue
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'আমার বুকিং / সিরিয়াল (${PartnerFinanceService.toBn(_bookings.length)})',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _activeTab == 1 ? Colors.white : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_activeTab == 1) ...[
            Builder(
              builder: (_) {
                final filteredBookings = _bookings
                    .where((b) => _matchesBookingDate(b) && _matchesBookingSearch(b))
                    .toList();
                final totalFee = filteredBookings.fold<double>(
                  0.0,
                  (s, b) =>
                      s +
                      ((b['fee'] as num?)?.toDouble() ??
                          (b['total'] as num?)?.toDouble() ??
                          0.0),
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Date Filter (সব | দিন | মাস | বছর | কাস্টম) + Search Icon
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final f in const [
                                  ('all', 'সব'),
                                  ('day', 'দিন'),
                                  ('month', 'মাস'),
                                  ('year', 'বছর'),
                                  ('custom', 'কাস্টম'),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(
                                        f.$2,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: _bookingDateFilter == f.$1
                                              ? Colors.white
                                              : null,
                                        ),
                                      ),
                                      selected: _bookingDateFilter == f.$1,
                                      selectedColor: PartnerTheme.primaryBlue,
                                      onSelected: (_) {
                                        if (f.$1 == 'custom') {
                                          _pickBookingCustomRange();
                                        } else {
                                          setState(() => _bookingDateFilter = f.$1);
                                        }
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => setState(() {
                            _showBookingSearch = !_showBookingSearch;
                            if (!_showBookingSearch) {
                              _bookingSearchCtrl.clear();
                              _bookingSearchQuery = '';
                            }
                          }),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: _showBookingSearch || _bookingSearchQuery.isNotEmpty
                                  ? PartnerTheme.primaryBlue
                                  : cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _showBookingSearch || _bookingSearchQuery.isNotEmpty
                                    ? PartnerTheme.primaryBlue
                                    : borderCol,
                              ),
                            ),
                            child: Icon(
                              _showBookingSearch
                                  ? Icons.close_rounded
                                  : Icons.search_rounded,
                              size: 19,
                              color: _showBookingSearch || _bookingSearchQuery.isNotEmpty
                                  ? Colors.white
                                  : PartnerTheme.primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_showBookingSearch) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _bookingSearchCtrl,
                        autofocus: true,
                        onChanged: (v) => setState(() => _bookingSearchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'ডাক্তার, রোগী বা চেম্বার খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                          prefixIcon: const Icon(Icons.search_rounded, size: 19),
                          suffixIcon: _bookingSearchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 17),
                                  onPressed: () {
                                    _bookingSearchCtrl.clear();
                                    setState(() => _bookingSearchQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                          filled: true,
                          fillColor: cardBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    // মোট বুকিং / ফি অ্যামাউন্ট কার্ড
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.medical_services_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'মোট বুকিং / ভিজিট ফি',
                                  style: TextStyle(
                                    color: Color(0xFFDBEAFE),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  PartnerFinanceService.formatTaka(totalFee),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${PartnerFinanceService.toBn(filteredBookings.length)}টি সিরিয়াল',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                );
              },
            ),
            if (_bookings
                .where((b) => _matchesBookingDate(b) && _matchesBookingSearch(b))
                .isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 38,
                      color: mutedCol.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'এই সময়কালে কোনো ডাক্তারের সিরিয়াল বুক করা হয়নি',
                      style: TextStyle(
                        fontSize: 13,
                        color: mutedCol,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ..._bookings
                  .where((b) => _matchesBookingDate(b) && _matchesBookingSearch(b))
                  .map((b) {
                final serial = (b['serial'] as num?)?.toInt() ?? 1;
                final completed = serial > 1 ? serial - 1 : 0;
                final remainingAhead = (serial - completed - 1).clamp(0, 999);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: PartnerTheme.primaryEmerald.withValues(
                        alpha: 0.35,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: PartnerTheme.primaryEmerald,
                            child: Text(
                              '#${PartnerFinanceService.toBn(serial)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${b['doctorName']}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${b['specialty']} • ${b['chamber']}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: mutedCol,
                                  ),
                                ),
                                if ((b['chamberLocation'] ?? '')
                                    .toString()
                                    .isNotEmpty)
                                  Text(
                                    'লোকেশন: ${b['chamberLocation']} • ${b['chamberPhone'] ?? ''}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: mutedCol,
                                    ),
                                  ),
                                const SizedBox(height: 2),
                                Text(
                                  'রোগী: ${b['patientName']} • ${b['date']} (${b['slot']})',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                                Text(
                                  'TXN ID: ${(b['txId']?.toString().isNotEmpty == true) ? b['txId'] : 'TXN-DOC-${serial.toString().padLeft(6, '0')}'}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF4F46E5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'ভাউচার দেখুন',
                            icon: const Icon(
                              Icons.receipt_long_rounded,
                              size: 20,
                              color: Color(0xFF4F46E5),
                            ),
                            onPressed: () {
                              final docTxId =
                                  (b['txId']?.toString().isNotEmpty == true)
                                      ? b['txId'].toString()
                                      : 'TXN-DOC-${serial.toString().padLeft(6, '0')}';
                              final feeVal =
                                  (b['fee'] as num?)?.toDouble() ??
                                      double.tryParse('${b['fee'] ?? ''}') ??
                                      0.0;
                              _showTransactionVoucherDialog(
                                context,
                                title: 'ডাক্তার সিরিয়াল ভাউচার',
                                txId: docTxId,
                                amount: feeVal,
                                rows: [
                                  ('সিরিয়াল নম্বর', '#${PartnerFinanceService.toBn(serial)}'),
                                  ('ডাক্তার', '${b['doctorName'] ?? '-'}'),
                                  ('বিশেষজ্ঞতা', '${b['specialty'] ?? '-'}'),
                                  ('চেম্বারের নাম', '${b['chamber'] ?? '-'}'),
                                  (
                                    'চেম্বারের লোকেশন',
                                    (b['chamberLocation']?.toString().isNotEmpty ==
                                            true)
                                        ? b['chamberLocation'].toString()
                                        : ((b['location']?.toString().isNotEmpty ==
                                                true)
                                            ? b['location'].toString()
                                            : AppLocationStore.shortLabel),
                                  ),
                                  ('রোগীর নাম', '${b['patientName'] ?? '-'}'),
                                  ('মোবাইল', '${b['phone'] ?? '-'}'),
                                  if ((b['note'] ?? b['problem'] ?? '')
                                      .toString()
                                      .trim()
                                      .isNotEmpty)
                                    (
                                      'সমস্যা / নোট',
                                      '${b['note'] ?? b['problem']}',
                                    ),
                                  ('তারিখ ও সময়', '${b['date'] ?? '-'} (${b['slot'] ?? '-'})'),
                                ],
                                onPdf: () => _downloadBookingSlipPdf(b),
                                onShare: () => _shareBookingSlip(b),
                              );
                            },
                          ),
                          IconButton(
                            tooltip: 'PDF ডাউনলোড',
                            icon: const Icon(
                              Icons.download_rounded,
                              size: 20,
                              color: PartnerTheme.primaryBlue,
                            ),
                            onPressed: () => _downloadBookingSlipPdf(b),
                          ),
                          IconButton(
                            tooltip: 'শেয়ার করুন',
                            icon: const Icon(
                              Icons.share_rounded,
                              size: 19,
                              color: PartnerTheme.primaryEmerald,
                            ),
                            onPressed: () => _shareBookingSlip(b),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: PartnerTheme.primaryBlue.withValues(
                            alpha: 0.08,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Column(
                              children: [
                                Text(
                                  'আপনার সিরিয়াল',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: mutedCol,
                                  ),
                                ),
                                Text(
                                  '#${PartnerFinanceService.toBn(serial)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              children: [
                                Text(
                                  'শেষ হয়েছে',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: mutedCol,
                                  ),
                                ),
                                Text(
                                  '${PartnerFinanceService.toBn(completed)}টি',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              children: [
                                Text(
                                  'আপনার আগে বাকি',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: mutedCol,
                                  ),
                                ),
                                Text(
                                  '${PartnerFinanceService.toBn(remainingAhead)} জন',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFEA580C),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: _selectedSpecialty == 'সব'
                          ? 'ডাক্তার, বিভাগ বা চেম্বার খুঁজুন...'
                          : 'বিভাগ: $_selectedSpecialty',
                      hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                          IconButton(
                            tooltip: 'ভয়েস সার্চ',
                            icon: Icon(
                              _isListening
                                  ? Icons.mic_rounded
                                  : Icons.mic_none_rounded,
                              size: 20,
                              color: _isListening
                                  ? PartnerTheme.dangerRose
                                  : PartnerTheme.primaryBlue,
                            ),
                            onPressed: _toggleVoiceSearch,
                          ),
                        ],
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: cardBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _openSpecialtyFilterSheet,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: _selectedSpecialty == 'সব'
                          ? cardBg
                          : PartnerTheme.primaryBlue.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _selectedSpecialty == 'সব'
                            ? borderCol
                            : PartnerTheme.primaryBlue,
                      ),
                    ),
                    child: const Icon(
                      Icons.filter_list_rounded,
                      size: 21,
                      color: PartnerTheme.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'উপলব্ধ ডাক্তারগণ',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.medical_services_outlined,
                      size: 38,
                      color: mutedCol.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${AppLocationStore.shortLabel} এলাকায় কোনো ডাক্তার পাওয়া যায়নি',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: mutedCol,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!AppLocationStore.isNationwide) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => AppLocationStore.save(
                          'সব বিভাগ',
                          'সব জেলা',
                          'সব উপজেলা',
                        ),
                        icon: const Icon(Icons.public_rounded, size: 17),
                        label: const Text('সারা দেশের ডাক্তার দেখুন'),
                      ),
                    ],
                  ],
                ),
              ),
            ...filtered.map(
              (doc) => InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _DoctorProfileDetailPage(
                      doctor: doc,
                      onBook: () => _bookDoctor(doc),
                    ),
                  ),
                ),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: PartnerTheme.primaryBlue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: PartnerTheme.primaryBlue,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc['name']!,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if ((doc['degree'] ?? '').isNotEmpty)
                              Text(
                                doc['degree']!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: mutedCol,
                                ),
                              ),
                            Text(
                              doc['specialty']!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.primaryBlue,
                              ),
                            ),
                            Text(
                              '${doc['chamber']} • ${doc['time']}',
                              style: TextStyle(fontSize: 11, color: mutedCol),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  'ভিজিট: ৳${doc['fee']}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '৪.৯ • বিস্তারিত',
                                  style: TextStyle(
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w600,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => _bookDoctor(doc),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: PartnerTheme.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'সিরিয়াল নিন',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class DoctorSerialBookingPage extends StatefulWidget {
  final Map<String, String> doc;
  final int nextSerial;

  const DoctorSerialBookingPage({
    super.key,
    required this.doc,
    required this.nextSerial,
  });

  @override
  State<DoctorSerialBookingPage> createState() =>
      _DoctorSerialBookingPageState();
}

class _DoctorSerialBookingPageState extends State<DoctorSerialBookingPage> {
  final _patientCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _apptDate = DateTime.now().add(const Duration(days: 1));
  String _slot = 'বিকাল ৫:০০';
  late Map<String, String> _selectedChamber;
  late List<Map<String, String>> _chambers;
  int _userRating = 0;

  @override
  void initState() {
    super.initState();
    final primary = widget.doc['chamber'] ?? 'প্রধান চেম্বার';
    _chambers = [
      {
        'name': primary,
        'location': 'ধানমন্ডি রোড ২, ঢাকা',
        'phone': '01711-002233',
      },
      {
        'name': 'প্রিয়ডিল হেলথ সেন্টার (চেম্বার ২)',
        'location': 'মিরপুর ১০ গোলচত্বর, ঢাকা',
        'phone': '01812-445566',
      },
      {
        'name': 'সদর হাসপাতাল রোড চেম্বার (চেম্বার ৩)',
        'location': 'উত্তরা সেক্টর ৭, ঢাকা',
        'phone': '01913-778899',
      },
    ];
    _selectedChamber = _chambers.first;
  }

  void _openRateDoctorDialog() {
    int tempStars = _userRating > 0 ? _userRating : 5;
    final reviewCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            '${widget.doc['name'] ?? ''} — রেটিং দিন',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    icon: Icon(
                      star <= tempStars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: Colors.amber,
                      size: 32,
                    ),
                    onPressed: () => setDlg(() => tempStars = star),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reviewCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'আপনার মতামত (ঐচ্ছিক)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('বাতিল'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() => _userRating = tempStars);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'আপনার ${PartnerFinanceService.toBn(tempStars)} স্টার রেটিং জমা হয়েছে!',
                    ),
                    backgroundColor: PartnerTheme.primaryEmerald,
                  ),
                );
              },
              child: const Text('রেটিং জমা দিন'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _patientCtrl.dispose();
    _phoneCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final doc = widget.doc;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ডাক্তার সিরিয়াল বুকিং',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          AppLocationStore.compactButton(context),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF0057FF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  child: const Icon(
                    Icons.medical_services_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc['name'] ?? '',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      if ((doc['degree'] ?? '').isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          doc['degree']!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        doc['specialty'] ?? '',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${doc['chamber'] ?? ''} • ${doc['time'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _userRating > 0
                                ? '৪.৯ (আপনার রেটিং: ${PartnerFinanceService.toBn(_userRating)}★)'
                                : '৪.৯ (১২০+ রোগীর রিভিউ)',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ডাক্তারের ভিজিট ফি',
                        style: TextStyle(fontSize: 12, color: mutedCol),
                      ),
                      Text(
                        '৳${doc['fee'] ?? '৭০০'}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _openRateDoctorDialog,
                  icon: const Icon(
                    Icons.star_rate_rounded,
                    size: 18,
                    color: Colors.amber,
                  ),
                  label: Text(
                    _userRating > 0 ? 'রেটিং আপডেট' : 'রেটিং দিন',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'চেম্বার নির্বাচন করুন',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _selectedChamber['name'],
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.local_hospital_outlined, size: 19),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              isDense: true,
            ),
            items: _chambers
                .map(
                  (c) => DropdownMenuItem(
                    value: c['name'],
                    child: Text(c['name']!),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _selectedChamber = _chambers.firstWhere(
                    (c) => c['name'] == v,
                  );
                });
              }
            },
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: PartnerTheme.primaryBlue.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: PartnerTheme.primaryBlue.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: PartnerTheme.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'লোকেশন: ${_selectedChamber['location']}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.phone_outlined,
                      size: 15,
                      color: PartnerTheme.primaryEmerald,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'চেম্বার ফোন: ${_selectedChamber['phone']}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'রোগীর তথ্য ও সময় নির্বাচন করুন',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _patientCtrl,
            decoration: InputDecoration(
              labelText: 'রোগীর নাম *',
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(11),
            ],
            decoration: InputDecoration(
              labelText: 'মোবাইল নম্বর (১১ সংখ্যা) *',
              hintText: '01XXXXXXXXX',
              prefixIcon: const Icon(Icons.phone_outlined, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _apptDate,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 60)),
              );
              if (picked != null && mounted) {
                setState(() => _apptDate = picked);
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'সাক্ষাতের তারিখ',
                prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                PartnerFinanceService.formatBnDate(_apptDate),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'সাক্ষাতের সময় (স্লট)',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                const [
                  'সকাল ১০:০০',
                  'দুপুর ১২:০০',
                  'বিকাল ৫:০০',
                  'সন্ধ্যা ৭:০০',
                ].map((s) {
                  final sel = s == _slot;
                  return ChoiceChip(
                    label: Text(s),
                    selected: sel,
                    selectedColor: PartnerTheme.primaryBlue,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: sel ? Colors.white : null,
                    ),
                    onSelected: (_) => setState(() => _slot = s),
                  );
                }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'সমস্যার সংক্ষিপ্ত বিবরণ (ঐচ্ছিক)',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () {
                final phoneDigits =
                    _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
                if (_patientCtrl.text.trim().isEmpty ||
                    phoneDigits.length != 11) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'অনুগ্রহ করে রোগীর নাম ও ১১ সংখ্যার মোবাইল নম্বর লিখুন',
                      ),
                      backgroundColor: PartnerTheme.dangerRose,
                    ),
                  );
                  return;
                }
                final ts = DateTime.now().millisecondsSinceEpoch;
                Navigator.pop(context, <String, dynamic>{
                  'txId': 'TXN-DOC-${(ts % 1000000).toString().padLeft(6, '0')}',
                  'serial': widget.nextSerial,
                  'doctorName': doc['name'],
                  'degree': doc['degree'],
                  'specialty': doc['specialty'],
                  'chamber': _selectedChamber['name'],
                  'chamberLocation': _selectedChamber['location'],
                  'chamberPhone': _selectedChamber['phone'],
                  'patientName': _patientCtrl.text.trim(),
                  'phone': _phoneCtrl.text.trim(),
                  'note': _noteCtrl.text.trim(),
                  'date': PartnerFinanceService.formatBnDate(_apptDate),
                  'slot': _slot,
                  'status': 'বুকিং নিশ্চিত',
                });
              },
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text(
                'সিরিয়াল নিশ্চিত করুন',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PersonalProfileEditScreen extends StatefulWidget {
  final AuthAccount account;

  const PersonalProfileEditScreen({super.key, required this.account});

  @override
  State<PersonalProfileEditScreen> createState() =>
      _PersonalProfileEditScreenState();
}

class _PersonalProfileEditScreenState extends State<PersonalProfileEditScreen> {
  static const String _extraKey = 'personal_profile_extra_v1';
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phone1Ctrl;
  final TextEditingController _phone2Ctrl = TextEditingController();
  late final TextEditingController _emailCtrl;
  final TextEditingController _detailAddrCtrl = TextEditingController();
  String _division = 'সব বিভাগ';
  String _district = 'সব জেলা';
  String _thana = 'সব উপজেলা';

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.account.name);
    _phone1Ctrl = TextEditingController(text: widget.account.phone);
    _emailCtrl = TextEditingController(text: widget.account.email);
    _loadExtra();
  }

  Future<void> _loadExtra() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_extraKey);
      if (raw != null && raw.isNotEmpty) {
        final d = jsonDecode(raw);
        if (d is Map) {
          _phone2Ctrl.text = d['phone2']?.toString() ?? '';
          _detailAddrCtrl.text = d['detailAddress']?.toString() ?? '';
          final div = d['division']?.toString() ?? 'সব বিভাগ';
          final dist = d['district']?.toString() ?? 'সব জেলা';
          final th = d['thana']?.toString() ?? 'সব উপজেলা';
          if (AppLocationStore.bdLocations.containsKey(div)) {
            _division = div;
            final dists = AppLocationStore.bdLocations[div]!;
            _district = dists.containsKey(dist) ? dist : 'সব জেলা';
            final ths = dists[_district] ?? ['সব উপজেলা'];
            _thana = ths.contains(th) ? th : 'সব উপজেলা';
          }
        }
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phone1Ctrl.dispose();
    _phone2Ctrl.dispose();
    _emailCtrl.dispose();
    _detailAddrCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _extraKey,
        jsonEncode({
          'name': _nameCtrl.text.trim(),
          'phone1': _phone1Ctrl.text.trim(),
          'phone2': _phone2Ctrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'division': _division,
          'district': _district,
          'thana': _thana,
          'detailAddress': _detailAddrCtrl.text.trim(),
        }),
      );
      if (_division != 'সব বিভাগ') {
        await AppLocationStore.save(_division, _district, _thana);
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ব্যক্তিগত প্রোফাইল সফলভাবে সংরক্ষণ হয়েছে!'),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final distMap =
        AppLocationStore.bdLocations[_division] ??
        {
          'সব জেলা': ['সব উপজেলা'],
        };
    final districts = distMap.keys.toList();
    if (!districts.contains(_district)) _district = 'সব জেলা';
    final thanas = distMap[_district] ?? ['সব উপজেলা'];
    if (!thanas.contains(_thana)) _thana = 'সব উপজেলা';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'প্রোফাইল এডিট করুন',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              labelText: 'নাম',
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone1Ctrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'ফোন নম্বর',
              prefixIcon: const Icon(Icons.phone_outlined, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone2Ctrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'ফোন নম্বর ২ (ঐচ্ছিক)',
              prefixIcon: const Icon(Icons.phone_android_outlined, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'ইমেইল অ্যাড্রেস',
              prefixIcon: const Icon(Icons.email_outlined, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'ঠিকানা (বিভাগ, জেলা ও থানা)',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  AppLocationStore.openPicker(context);
                  final v = AppLocationStore.notifier.value;
                  setState(() {
                    _division = v.division;
                    _district = v.district;
                    _thana = v.upazila;
                  });
                },
                icon: const Icon(
                  Icons.my_location_rounded,
                  size: 16,
                  color: Color(0xFF0D9488),
                ),
                label: const Text(
                  'লোকেশন পিকার',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0D9488),
                  ),
                ),
              ),
            ],
          ),
          ValueListenableBuilder(
            valueListenable: AppLocationStore.notifier,
            builder: (ctx, loc, _) => InkWell(
              onTap: () => AppLocationStore.openPicker(ctx),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      color: Color(0xFF0D9488),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'নির্বাচিত এলাকা (Current Location)',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            AppLocationStore.shortLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'পরিবর্তন ▾',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0D9488),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: _division,
            decoration: InputDecoration(
              labelText: 'বিভাগ',
              prefixIcon: const Icon(Icons.map_outlined, size: 18),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            items: AppLocationStore.bdLocations.keys
                .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _division = v;
                  _district = 'সব জেলা';
                  _thana = 'সব উপজেলা';
                });
              }
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _district,
            decoration: InputDecoration(
              labelText: 'জেলা',
              prefixIcon: const Icon(Icons.location_city_outlined, size: 18),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            items: districts
                .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _district = v;
                  _thana = 'সব উপজেলা';
                });
              }
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _thana,
            decoration: InputDecoration(
              labelText: 'থানা / উপজেলা',
              prefixIcon: const Icon(Icons.my_location_rounded, size: 18),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            items: thanas
                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _thana = v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _detailAddrCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'বিস্তারিত ঠিকানা (বাসা / রোড / এলাকা)',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: const Text(
                'তথ্য সংরক্ষণ করুন',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. PERSONAL "ডিল" TAB SCREEN (ই-কমার্স শপিং + ডাক্তার সিরিয়াল)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalDealsTabScreen extends StatelessWidget {
  const PersonalDealsTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PersonalHotDealsFeed();
  }
}

class _PersonalHotDealsFeed extends StatefulWidget {
  const _PersonalHotDealsFeed();

  @override
  State<_PersonalHotDealsFeed> createState() => _PersonalHotDealsFeedState();
}

class _PersonalHotDealsFeedState extends State<_PersonalHotDealsFeed> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _searchQuery = '';
  final String _selectedCat = 'সব';

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ভয়েস সার্চ চালু করা যায়নি — মাইক্রোফোন অনুমতি যাচাই করুন',
            ),
          ),
        );
        return;
      }
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _searchQuery = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  void _openHouseRentSheet() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PersonalHouseRentScreen()),
    );
  }

  static const List<({String name, IconData icon, Color color})> _catCards = [
    (name: 'সব', icon: Icons.apps_rounded, color: PartnerTheme.primaryBlue),
    (
      name: 'নিত্যপ্রয়োজনীয়',
      icon: Icons.shopping_basket_rounded,
      color: Color(0xFF059669),
    ),
    (
      name: 'গার্মেন্টস',
      icon: Icons.checkroom_rounded,
      color: Color(0xFF7C3AED),
    ),
    (
      name: 'ইলেকট্রনিক্স',
      icon: Icons.devices_other_rounded,
      color: Color(0xFF0284C7),
    ),
    (name: 'বেবি শপ', icon: Icons.child_care_rounded, color: Color(0xFFEA580C)),
    (name: 'কসমেটিকস', icon: Icons.spa_rounded, color: Color(0xFFDB2777)),
  ];

  Widget _dealServiceBox({
    required BuildContext context,
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: mutedCol),
                  ),
                ],
              ),
            ),
          ],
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

    final liveProducts = PartnerFinanceService.products
        .where((p) => p.isActive)
        .toList();
    final allProducts = liveProducts.isNotEmpty
        ? liveProducts
        : <BusinessProduct>[
            BusinessProduct(
              id: 'DEMO-PRD-001',
              name: 'প্রিমিয়াম কটন টি-শার্ট (ডেমো)',
              sku: 'DEMO-001',
              category: 'গার্মেন্টস',
              unit: 'পিস',
              stock: 25,
              buyPrice: 320,
              sellPrice: 450,
              brand: 'PriyoDeal',
            ),
          ];
    final qLow = _searchQuery.trim().toLowerCase();
    final searchedProducts = qLow.isEmpty
        ? allProducts
        : allProducts
              .where(
                (p) =>
                    p.name.toLowerCase().contains(qLow) ||
                    p.category.toLowerCase().contains(qLow),
              )
              .toList();
    final hotProducts = searchedProducts.take(6).toList();
    final catFiltered = _selectedCat == 'সব'
        ? searchedProducts
        : searchedProducts
              .where(
                (p) =>
                    p.category.toLowerCase().contains(
                      _selectedCat.toLowerCase(),
                    ) ||
                    p.name.toLowerCase().contains(_selectedCat.toLowerCase()),
              )
              .toList();

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        // 0. SCALABLE SERVICE BOXES (ক্লিক করলে নিজ নিজ পূর্ণাঙ্গ পেজে যাবে)
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.15,
          children: [
            _dealServiceBox(
              context: context,
              cardBg: cardBg,
              borderCol: borderCol,
              mutedCol: mutedCol,
              icon: Icons.shopping_bag_rounded,
              color: PartnerTheme.primaryBlue,
              title: 'শপিং ও দোকান',
              subtitle: 'এলাকাভিত্তিক দোকান ও পণ্য',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalShoppingScreen(),
                ),
              ),
            ),
            _dealServiceBox(
              context: context,
              cardBg: cardBg,
              borderCol: borderCol,
              mutedCol: mutedCol,
              icon: Icons.medical_services_rounded,
              color: const Color(0xFF0D9488),
              title: 'ডাক্তার সিরিয়াল',
              subtitle: 'বিশেষজ্ঞ ডাক্তার বুকিং',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalDoctorBookingScreen(),
                ),
              ),
            ),
            _dealServiceBox(
              context: context,
              cardBg: cardBg,
              borderCol: borderCol,
              mutedCol: mutedCol,
              icon: Icons.home_work_rounded,
              color: const Color(0xFFEA580C),
              title: 'বাসা ভাড়া',
              subtitle: 'ফ্যামিলি ও অফিস To-Let',
              onTap: _openHouseRentSheet,
            ),
            _dealServiceBox(
              context: context,
              cardBg: cardBg,
              borderCol: borderCol,
              mutedCol: mutedCol,
              icon: Icons.flight_takeoff_rounded,
              color: const Color(0xFF7C3AED),
              title: 'ট্যুর অ্যান্ড ট্রাভেলস',
              subtitle: 'ট্যুর প্যাকেজ, হোটেল ও টিকিট',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalTourTravelsScreen(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Unified Order & Tracking Dashboard Card across ALL Deal services
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const PersonalShoppingScreen(initialTab: 1),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: Colors.white24,
                  child: Icon(
                    Icons.local_shipping_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'সকল সেবার অর্ডার ও ট্র্যাকিং ড্যাশবোর্ড',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'দিন, সপ্তাহ, মাস, বছর ও কাস্টম ফিল্টারসহ পেন্ডিং ও সম্পন্ন অর্ডার দেখুন',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 1. HOT PRODUCTS SECTION FIRST
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFEA580C).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.local_fire_department_rounded,
                size: 18,
                color: Color(0xFFEA580C),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'হট প্রোডাক্টস (ট্রেন্ডিং ডিল)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalShoppingScreen(),
                ),
              ),
              child: const Text(
                'সব দেখুন ›',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (hotProducts.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Text(
              'কোনো হট প্রোডাক্ট এখনো যুক্ত হয়নি। অ্যাডমিন/দোকান থেকে পণ্য যুক্ত করলেই এখানে সবার আগে দেখাবে।',
              style: TextStyle(fontSize: 12.5, color: mutedCol),
            ),
          )
        else
          SizedBox(
            height: 205,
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
                    width: 148,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFEA580C).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: double.infinity,
                                  child: ProductImageThumb(imagePath: imgPath),
                                ),
                              ),
                              Positioned(
                                top: 6,
                                left: 6,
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
                                      fontSize: 9.5,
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
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          p.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10, color: mutedCol),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          PartnerFinanceService.formatTaka(p.sellPrice),
                          style: const TextStyle(
                            fontSize: 14,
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
        const SizedBox(height: 14),

        // 3. FILTERED PRODUCTS
        Row(
          children: [
            Text(
              _selectedCat == 'সব'
                  ? 'সব ডিল ও পণ্য'
                  : '$_selectedCat — পণ্যসমূহ',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              '${PartnerFinanceService.toBn(catFiltered.length)}টি',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: mutedCol,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (catFiltered.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderCol),
            ),
            child: Center(
              child: Text(
                'এই ক্যাটাগরিতে এখনো কোনো পণ্য পাওয়া যায়নি',
                style: TextStyle(fontSize: 12.5, color: mutedCol),
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.82,
            ),
            itemCount: catFiltered.length,
            itemBuilder: (_, i) {
              final p = catFiltered[i];
              final imgPath = (p.imageAsset != null && p.imageAsset!.isNotEmpty)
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
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: double.infinity,
                            child: ProductImageThumb(imagePath: imgPath),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        PartnerFinanceService.formatTaka(p.sellPrice),
                        style: const TextStyle(
                          fontSize: 14,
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
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. PERSONAL "হিসাব" TAB SCREEN (মোট ব্যালেন্স, ওয়ালেট, টিম ম্যানেজমেন্ট ও হিসাব)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalHisabTabScreen extends StatefulWidget {
  final VoidCallback onOpenBudget;
  final VoidCallback onOpenCashBook;
  final VoidCallback onOpenLedger;
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenExpense;
  final VoidCallback onOpenTransfer;
  final VoidCallback onOpenReport;

  const PersonalHisabTabScreen({
    super.key,
    required this.onOpenBudget,
    required this.onOpenCashBook,
    required this.onOpenLedger,
    required this.onOpenAccounts,
    required this.onOpenExpense,
    required this.onOpenTransfer,
    required this.onOpenReport,
  });

  @override
  State<PersonalHisabTabScreen> createState() => _PersonalHisabTabScreenState();
}

class _PersonalHisabTabScreenState extends State<PersonalHisabTabScreen> {
  double _walletTotal = 0;
  double _cashbackTotal = 0;
  double _referralTotal = 0;
  double _budgetLimit = 0;
  double _savingsTotal = 0;
  String _periodMode = 'month'; // day, month, year, custom
  DateTimeRange? _customRange;

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      initialDateRange:
          _customRange ??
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

  static const String _tileOrderKey = 'personal_hisab_tile_order_v1';
  List<String> _tileOrder = [
    'team',
    'wallet',
    'budget',
    'report_daily',
    'ledger',
    'expense',
    'accounts',
    'transfer',
    'report',
  ];

  @override
  void initState() {
    super.initState();
    _loadWallet();
    _loadTileOrder();
  }

  Future<void> _loadTileOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_tileOrderKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        setState(() {
          final valid = saved.where((k) => _tileOrder.contains(k)).toList();
          for (final k in _tileOrder) {
            if (!valid.contains(k)) valid.add(k);
          }
          _tileOrder = valid;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveTileOrder(List<String> order) async {
    setState(() => _tileOrder = order);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_tileOrderKey, order);
    } catch (_) {}
  }

  void _openReorderSheet(
    Map<
      String,
      ({
        IconData icon,
        Color color,
        String title,
        String sub,
        VoidCallback onTap,
      })
    >
    tileMap,
  ) {
    final tempOrder = List<String>.from(_tileOrder);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => FractionallySizedBox(
          heightFactor: 0.72,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.swap_vert_rounded,
                      color: PartnerTheme.primaryBlue,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'হিসাবের তালিকা সাজান (উপরে / নিচে)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: tempOrder.length,
                    onReorderItem: (oldIdx, newIdx) {
                      setSheet(() {
                        final item = tempOrder.removeAt(oldIdx);
                        tempOrder.insert(newIdx, item);
                      });
                    },
                    itemBuilder: (_, i) {
                      final key = tempOrder[i];
                      final t = tileMap[key]!;
                      return ListTile(
                        key: ValueKey(key),
                        leading: Icon(t.icon, color: t.color),
                        title: Text(
                          t.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: const Icon(Icons.drag_handle_rounded),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      _saveTileOrder(tempOrder);
                      Navigator.pop(ctx);
                    },
                    child: const Text(
                      'সংরক্ষণ করুন',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _loadWallet() async {
    final list = await PersonalWalletStore.load();
    final budgets = await PersonalBudgetStore.load();
    final budgetSum = PersonalBudgetStore.summarize(budgets);
    final savingsSum = await PersonalSavingsStore.totalDeposited();
    double cb = 0;
    double ref = 0;
    double wdr = 0;
    for (final e in list) {
      final amt = (e['amount'] as num?)?.toDouble() ?? 0;
      if (e['type'] == 'cashback') {
        cb += amt;
      } else if (e['type'] == 'withdraw') {
        wdr += amt;
      } else {
        ref += amt;
      }
    }
    if (mounted) {
      setState(() {
        _cashbackTotal = cb;
        _referralTotal = ref;
        _budgetLimit = budgetSum.totalLimit;
        _savingsTotal = savingsSum;
        _walletTotal = (cb + ref - wdr).clamp(0.0, double.infinity);
      });
    }
  }

  Widget _hisabMiniStat({
    required Color cardBg,
    required Color borderCol,
    required String label,
    required double amount,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                PartnerFinanceService.formatTaka(amount),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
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
    final cashBal = PartnerFinanceService.cashBalance;
    final bankBal = PartnerFinanceService.bankBalance;
    final mfsBal = PartnerFinanceService.mfsBalance;
    final totalBalance = cashBal + bankBal + mfsBal;

    final tileMap =
        <
          String,
          ({
            IconData icon,
            Color color,
            String title,
            String sub,
            VoidCallback onTap,
          })
        >{
          'team': (
            icon: Icons.groups_3_rounded,
            color: const Color(0xFF7C3AED),
            title: 'রেফারেল ম্যানেজমেন্ট',
            sub: 'রেফারেল সদস্য, ক্রয়ের পরিমাণ ও অর্জিত কমিশন দেখুন',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PersonalTeamManagementScreen(),
              ),
            ),
          ),
          'wallet': (
            icon: Icons.account_balance_wallet_rounded,
            color: const Color(0xFFEA580C),
            title: 'ক্যাশব্যাক ও ওয়ালেট',
            sub:
                'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(_cashbackTotal)} • রেফারেল ${PartnerFinanceService.formatTaka(_referralTotal)}',
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PersonalWalletReportScreen(),
                ),
              );
              await _loadWallet();
            },
          ),
          'budget': (
            icon: Icons.pie_chart_outline_rounded,
            color: PartnerTheme.primaryBlue,
            title: 'ব্যক্তিগত বাজেট',
            sub: 'খাত অনুযায়ী বাজেট, খরচ ও % হিসাব',
            onTap: widget.onOpenBudget,
          ),
          'report_daily': (
            icon: Icons.menu_book_rounded,
            color: const Color(0xFFD97706),
            title: 'রিপোর্ট',
            sub: 'প্রতিদিনের আয় ও ব্যয়ের তালিকা',
            onTap: widget.onOpenCashBook,
          ),
          'ledger': (
            icon: Icons.groups_outlined,
            color: const Color(0xFF0D9488),
            title: 'দেনা-পাওনা',
            sub: 'ব্যক্তিগত পাওনা ও দেনার হিসাব',
            onTap: widget.onOpenLedger,
          ),
          'expense': (
            icon: Icons.receipt_long_outlined,
            color: PartnerTheme.dangerRose,
            title: 'আয়-খরচ যুক্ত করুন',
            sub: 'নতুন ব্যক্তিগত আয় ও খরচ এন্ট্রি',
            onTap: () async {
              final saved = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => const PersonalIncomeExpenseAddScreen(
                    defaultIncome: false,
                    saveDirectly: true,
                  ),
                ),
              );
              if (saved == true && mounted) setState(() {});
            },
          ),
          'accounts': (
            icon: Icons.account_balance_outlined,
            color: const Color(0xFF4F46E5),
            title: 'ব্যাংক ও MFS',
            sub: 'ক্যাশ, ব্যাংক ও বিকাশ/নগদ ব্যালেন্স',
            onTap: widget.onOpenAccounts,
          ),
          'transfer': (
            icon: Icons.swap_horiz_rounded,
            color: const Color(0xFF0284C7),
            title: 'ফান্ড ট্রান্সফার',
            sub: 'এক অ্যাকাউন্ট থেকে অন্য অ্যাকাউন্টে',
            onTap: widget.onOpenTransfer,
          ),
          'report': (
            icon: Icons.bar_chart_rounded,
            color: PartnerTheme.primaryEmerald,
            title: 'আয়-ব্যয় রিপোর্ট',
            sub: 'মাসিক ও বাৎসরিক পূর্ণাঙ্গ রিপোর্ট',
            onTap: widget.onOpenReport,
          ),
        };
    final tiles = _tileOrder
        .where(tileMap.containsKey)
        .map((k) => tileMap[k]!)
        .toList();

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // Top Period Filter Strip: দিন | মাস | বছর | কাস্টম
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
                      _pickCustomRange();
                    } else {
                      setState(() => _periodMode = key);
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
              if (key != 'custom') const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 10),
        // Top Summary Cards: মোট ব্যালেন্স | ওয়ালেট (কমিশন ও ক্যাশব্যাক)
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: widget.onOpenAccounts,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0066CC), Color(0xFF0095D9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.account_balance_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'মোট ব্যালেন্স',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        PartnerFinanceService.formatTaka(totalBalance),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ক্যাশ ${PartnerFinanceService.formatTaka(cashBal)} • ব্যাংক ${PartnerFinanceService.formatTaka(bankBal)} • MFS ${PartnerFinanceService.formatTaka(mfsBal)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          height: 1.25,
                          color: Colors.white.withValues(alpha: 0.90),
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
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PersonalWalletReportScreen(),
                    ),
                  );
                  await _loadWallet();
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFEA580C), Color(0xFFF59E0B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'ওয়ালেট',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        PartnerFinanceService.formatTaka(_walletTotal),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ক্যাশব্যাক ও কমিশন ›',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // 6-Metric Compact Summary Grid: পাওনা | দেনা | মোট আয় | মোট ব্যয় | বাজেট | সঞ্চয়
        Builder(
          builder: (_) {
            final now = DateTime.now();
            double inc = 0;
            double exp = 0;
            for (final t in PartnerFinanceService.transactions) {
              bool match = true;
              if (_periodMode == 'day') {
                match =
                    t.timestamp.year == now.year &&
                    t.timestamp.month == now.month &&
                    t.timestamp.day == now.day;
              } else if (_periodMode == 'month') {
                match =
                    t.timestamp.year == now.year &&
                    t.timestamp.month == now.month;
              } else if (_periodMode == 'year') {
                match = t.timestamp.year == now.year;
              } else if (_periodMode == 'custom' && _customRange != null) {
                final s = DateTime(
                  _customRange!.start.year,
                  _customRange!.start.month,
                  _customRange!.start.day,
                );
                final e = DateTime(
                  _customRange!.end.year,
                  _customRange!.end.month,
                  _customRange!.end.day,
                  23,
                  59,
                  59,
                );
                match = !t.timestamp.isBefore(s) && !t.timestamp.isAfter(e);
              }
              if (!match) continue;
              if (t.type == TransactionType.cashIn) {
                inc += t.amount;
              } else {
                exp += t.amount;
              }
            }
            return Column(
              children: [
                Row(
                  children: [
                    _hisabMiniStat(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      label: 'পাওনা',
                      amount: PartnerFinanceService.totalCustomerDues,
                      color: PartnerTheme.primaryEmerald,
                      onTap: widget.onOpenLedger,
                    ),
                    const SizedBox(width: 8),
                    _hisabMiniStat(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      label: 'দেনা',
                      amount: PartnerFinanceService.totalSupplierPayables,
                      color: PartnerTheme.dangerRose,
                      onTap: widget.onOpenLedger,
                    ),
                    const SizedBox(width: 8),
                    _hisabMiniStat(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      label: 'মোট আয়',
                      amount: inc,
                      color: PartnerTheme.primaryBlue,
                      onTap: widget.onOpenReport,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _hisabMiniStat(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      label: 'মোট ব্যয়',
                      amount: exp,
                      color: const Color(0xFFEA580C),
                      onTap: widget.onOpenReport,
                    ),
                    const SizedBox(width: 8),
                    _hisabMiniStat(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      label: 'বাজেট',
                      amount: _budgetLimit,
                      color: const Color(0xFF7C3AED),
                      onTap: widget.onOpenBudget,
                    ),
                    const SizedBox(width: 8),
                    _hisabMiniStat(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      label: 'সঞ্চয়',
                      amount: _savingsTotal,
                      color: const Color(0xFF0D9488),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PersonalSavingsScreen(),
                          ),
                        );
                        await _loadWallet();
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'ব্যক্তিগত হিসাব-নিকাশ',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            InkWell(
              onTap: () => _openReorderSheet(tileMap),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.swap_vert_rounded,
                      size: 19,
                      color: PartnerTheme.primaryBlue,
                    ),
                    const SizedBox(width: 3),
                    const Text(
                      'সাজান',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.0,
          children: tiles.map((t) {
            return InkWell(
              onTap: t.onTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: t.color.withValues(alpha: 0.13),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(t.icon, color: t.color, size: 20),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      t.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        height: 1.18,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 5. PERSONAL WALLET REPORT SCREEN (ক্যাশব্যাক বনাম রেফারেল কমিশন রিপোর্ট)
// ─────────────────────────────────────────────────────────────────────────────
class _PersonalWalletWithdrawPage extends StatefulWidget {
  final double availableBalance;

  const _PersonalWalletWithdrawPage({required this.availableBalance});

  @override
  State<_PersonalWalletWithdrawPage> createState() =>
      _PersonalWalletWithdrawPageState();
}

class _PersonalWalletWithdrawPageState
    extends State<_PersonalWalletWithdrawPage> {
  String _method = 'বিকাশ';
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
          content: Text('ওয়ালেটে পর্যাপ্ত ব্যালেন্স নেই'),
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
    final isBank = _method == 'ব্যাংক অ্যাকাউন্ট';
    final displayAcc = isBank && _bankNameCtrl.text.trim().isNotEmpty
        ? '${_bankNameCtrl.text.trim()} • $accNum'
        : accNum;
    Navigator.of(context).pop(<String, dynamic>{
      'method': _method,
      'accountNumber': displayAcc,
      'amount': amt,
      'note': _noteCtrl.text.trim(),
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
                    'উত্তোলনযোগ্য ওয়ালেট ব্যালেন্স',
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
                  ('বিকাশ', Icons.phone_android_rounded),
                  ('নগদ', Icons.account_balance_wallet_outlined),
                  ('রকেট', Icons.send_to_mobile_rounded),
                  ('ব্যাংক অ্যাকাউন্ট', Icons.account_balance_outlined),
                ]) ...[
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _method = label),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 4,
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
                              label == 'ব্যাংক অ্যাকাউন্ট' ? 'ব্যাংক' : label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                  if (label != 'ব্যাংক অ্যাকাউন্ট') const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 14),
            // সেভ করা ব্যাংক / মোবাইল ব্যাংকিং অ্যাকাউন্ট নির্বাচন
            Builder(
              builder: (_) {
                final savedAccounts = PartnerFinanceService.accounts
                    .where((a) => isBank ? a.type == 'bank' : a.type == 'mfs')
                    .toList();
                if (savedAccounts.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBank
                          ? 'আপনার সংরক্ষিত ব্যাংক অ্যাকাউন্ট'
                          : 'আপনার সংরক্ষিত মোবাইল ব্যাংকিং',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 64,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: savedAccounts.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final acc = savedAccounts[i];
                          final accNum = acc.accountNumber ?? '';
                          return InkWell(
                            onTap: () => setState(() {
                              if (isBank) {
                                _bankNameCtrl.text = acc.name;
                                if (accNum.isNotEmpty) {
                                  _numberCtrl.text = accNum;
                                }
                              } else {
                                if (accNum.isNotEmpty) {
                                  _numberCtrl.text = accNum;
                                }
                              }
                            }),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: PartnerTheme.primaryBlue
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  buildAccountBrandLogo(acc, isBank, size: 34),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        acc.name,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (accNum.isNotEmpty)
                                        Text(
                                          accNum,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: Color(0xFF64748B),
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
                    const SizedBox(height: 12),
                  ],
                );
              },
            ),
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
              maxLength: isBank ? null : 11,
              decoration: InputDecoration(
                labelText: isBank
                    ? 'ব্যাংক অ্যাকাউন্ট নাম্বার'
                    : '$_method নম্বর (১১ সংখ্যা)',
                hintText: isBank ? 'অ্যাকাউন্ট নাম্বার লিখুন' : '01XXXXXXXXX',
                counterText: '',
                prefixIcon: Icon(
                  isBank ? Icons.numbers_rounded : Icons.phone_android_rounded,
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
                icon: const Icon(Icons.lock_outline_rounded, size: 19),
                label: const Text(
                  'পাসওয়ার্ড দিয়ে উত্তোলন নিশ্চিত করুন',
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

class PersonalWalletReportScreen extends StatefulWidget {
  const PersonalWalletReportScreen({super.key});

  @override
  State<PersonalWalletReportScreen> createState() =>
      _PersonalWalletReportScreenState();
}

class _PersonalWalletReportScreenState
    extends State<PersonalWalletReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _searchQuery = '';
  List<Map<String, dynamic>> _entries = [];
  String _filter = 'all'; // all, cashback, referral, withdraw
  String _datePreset = 'all'; // today, week, month, year, all, custom
  DateTimeRange? _customRange;

  String get _dateLabel {
    switch (_datePreset) {
      case 'today':
        return 'দিন';
      case 'week':
        return 'সপ্তাহ';
      case 'month':
        return 'মাস';
      case 'year':
        return 'বছর';
      case 'custom':
        if (_customRange == null) return 'কাস্টম';
        final s = _customRange!.start;
        final e = _customRange!.end;
        return '${PartnerFinanceService.toBn(s.day)}/${PartnerFinanceService.toBn(s.month)} - ${PartnerFinanceService.toBn(e.day)}/${PartnerFinanceService.toBn(e.month)}';
      default:
        return 'সব সময়';
    }
  }

  DateTime? _parseWalletEntryDate(Map<String, dynamic> e) {
    for (final key in const ['rawDateIso', 'createdAt', 'date']) {
      final raw = (e[key] ?? '').toString().trim();
      if (raw.isEmpty) continue;
      final iso = DateTime.tryParse(raw);
      if (iso != null) return iso;
      const bnDigits = '০১২৩৪৫৬৭৮৯';
      final ascii = raw.split('').map((ch) {
        final i = bnDigits.indexOf(ch);
        return i >= 0 ? i.toString() : ch;
      }).join().replaceAll(',', '');
      final mNames = <String, int>{
        'জানু': 1, 'ফেব্রু': 2, 'মার্চ': 3, 'এপ্রিল': 4, 'মে': 5, 'জুন': 6,
        'জুলাই': 7, 'আগস্ট': 8, 'সেপ্টে': 9, 'অক্টো': 10, 'নভে': 11, 'ডিসে': 12,
      };
      int? month;
      for (final entry in mNames.entries) {
        if (ascii.contains(entry.key)) {
          month = entry.value;
          break;
        }
      }
      final nums = RegExp(r'\d+')
          .allMatches(ascii)
          .map((m) => int.tryParse(m.group(0)!) ?? 0)
          .toList();
      if (month != null && nums.length >= 2) {
        final day = nums[0].clamp(1, 31);
        final year = nums.last >= 2000 ? nums.last : DateTime.now().year;
        return DateTime(year, month, day);
      }
    }
    return null;
  }

  bool _matchesDatePreset(Map<String, dynamic> e) {
    if (_datePreset == 'all') return true;
    final dt = _parseWalletEntryDate(e);
    if (dt == null) return false;
    final now = DateTime.now();
    if (_datePreset == 'today') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }
    if (_datePreset == 'week') {
      final weekAgo = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 6));
      return !dt.isBefore(weekAgo);
    }
    if (_datePreset == 'month') {
      return dt.year == now.year && dt.month == now.month;
    }
    if (_datePreset == 'year') {
      return dt.year == now.year;
    }
    if (_datePreset == 'custom' && _customRange != null) {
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

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      initialDateRange:
          _customRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      saveText: 'প্রয়োগ করুন',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _datePreset = 'custom';
      });
    }
  }

  void _showWithdrawVoucher(Map<String, dynamic> entry) {
    final amt = (entry['amount'] as num?)?.toDouble() ?? 0;
    final status = entry['status']?.toString() ?? 'পেন্ডিং';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: PartnerTheme.warningAmber.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: PartnerTheme.warningAmber,
                size: 28,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'উত্তোলন ভাউচার',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: PartnerTheme.warningAmber.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$status • অ্যাডমিন অনুমোদনের অপেক্ষায়',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              PartnerFinanceService.formatTaka(amt),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: PartnerTheme.primaryBlue,
              ),
            ),
            const Divider(height: 22),
            _voucherRow('ভাউচার আইডি', entry['id']?.toString() ?? ''),
            _voucherRow('মাধ্যম', entry['source']?.toString() ?? ''),
            if ((entry['accountNumber']?.toString() ?? '').isNotEmpty)
              _voucherRow('অ্যাকাউন্ট', entry['accountNumber'].toString()),
            _voucherRow('তারিখ', entry['date']?.toString() ?? ''),
            _voucherRow('স্ট্যাটাস', status),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'ঠিক আছে',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _voucherRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3.5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(
          value,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await PersonalWalletStore.load();
    if (mounted) setState(() => _entries = list);
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ভয়েস সার্চ চালু করা যায়নি — মাইক্রোফোন অনুমতি যাচাই করুন',
            ),
          ),
        );
        return;
      }
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _searchQuery = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'তারিখ ফিল্টার নির্বাচন করুন',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final d in const [
                  ('today', 'আজ'),
                  ('week', 'এই সপ্তাহ'),
                  ('month', 'এই মাস'),
                  ('year', 'এই বছর'),
                  ('all', 'সব সময়'),
                ])
                  ChoiceChip(
                    label: Text(d.$2),
                    selected: _datePreset == d.$1,
                    selectedColor: PartnerTheme.primaryBlue,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _datePreset == d.$1 ? Colors.white : null,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _datePreset = d.$1;
                        _customRange = null;
                      });
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                final now = DateTime.now();
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(now.year - 3),
                  lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
                  initialDateRange:
                      _customRange ??
                      DateTimeRange(
                        start: DateTime(now.year, now.month, 1),
                        end: now,
                      ),
                  helpText: 'তারিখ নির্বাচন করুন',
                  saveText: 'প্রয়োগ করুন',
                );
                if (picked != null && mounted) {
                  setState(() {
                    _customRange = picked;
                    _datePreset = 'custom';
                  });
                }
              },
              icon: const Icon(Icons.date_range_rounded, size: 17),
              label: const Text(
                'কাস্টম তারিখ নির্বাচন করুন',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export(
    List<Map<String, dynamic>> list,
    double cashbackSum,
    double referralSum, {
    required bool isExcel,
  }) async {
    final rows = list.map((e) {
      final isCb = e['type'] == 'cashback';
      final amt = (e['amount'] as num?)?.toDouble() ?? 0;
      final pAmt = (e['purchaseAmount'] as num?)?.toDouble() ?? 0;
      return [
        e['date']?.toString() ?? '',
        e['title']?.toString() ?? '',
        isCb ? 'ক্যাশব্যাক' : 'রেফারেল কমিশন',
        PartnerFinanceService.formatTaka(pAmt),
        PartnerFinanceService.formatTaka(amt),
      ];
    }).toList();
    final sub =
        'মোট ওয়ালেট: ${PartnerFinanceService.formatTaka(cashbackSum + referralSum)} • ক্যাশব্যাক: ${PartnerFinanceService.formatTaka(cashbackSum)} • রেফারেল: ${PartnerFinanceService.formatTaka(referralSum)}';
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'ওয়ালেট — ক্যাশব্যাক ও রেফারেল কমিশন রিপোর্ট',
          subtitle: sub,
          headers: const [
            'তারিখ',
            'বিবরণ',
            'ধরন',
            'ক্রয় মূল্য',
            'প্রাপ্ত টাকা',
          ],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'ওয়ালেট — ক্যাশব্যাক ও রেফারেল কমিশন রিপোর্ট',
          subtitle: sub,
          headers: const [
            'তারিখ',
            'বিবরণ',
            'ধরন',
            'ক্রয় মূল্য',
            'প্রাপ্ত টাকা',
          ],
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

  Future<void> _openWithdrawDialog(double availableBalance) async {
    if (!mounted) return;
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _PersonalWalletWithdrawPage(availableBalance: availableBalance),
      ),
    );
    if (res == null) return;
    final created = await PersonalWalletStore.addWithdraw(
      method: '${res['method'] ?? 'বিকাশ'}',
      accountNumber: '${res['accountNumber'] ?? ''}',
      amount: (res['amount'] as num?)?.toDouble() ?? 0,
    );
    await _load();
    if (mounted) {
      _showWithdrawVoucher(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final dateMatched = _entries.where(_matchesDatePreset).toList();
    double cashbackSum = 0;
    double referralSum = 0;
    double withdrawSum = 0;
    for (final e in dateMatched) {
      final a = (e['amount'] as num?)?.toDouble() ?? 0;
      if (e['type'] == 'cashback') {
        cashbackSum += a;
      } else if (e['type'] == 'withdraw') {
        withdrawSum += a;
      } else {
        referralSum += a;
      }
    }
    final total = (cashbackSum + referralSum - withdrawSum).clamp(
      0.0,
      double.infinity,
    );

    final q = _searchQuery.trim().toLowerCase();
    final filtered = dateMatched.where((e) {
      if (_filter != 'all' && e['type'] != _filter) return false;
      if (q.isNotEmpty) {
        final hay =
            '${e['title'] ?? ''} ${e['source'] ?? ''} ${e['date'] ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ওয়ালেট ও কমিশন রিপোর্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
            onPressed: () =>
                _export(filtered, cashbackSum, referralSum, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, size: 20),
            onPressed: () =>
                _export(filtered, cashbackSum, referralSum, isExcel: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              children: [
                // Search Bar + Voice Icon + Filter Button (তারিখ ও ক্যাটাগরি ফিল্টার)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'ক্যাশব্যাক বা রেফারেল খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_searchQuery.isNotEmpty)
                                IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                              IconButton(
                                tooltip: 'ভয়েস সার্চ',
                                icon: Icon(
                                  _isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 20,
                                  color: _isListening
                                      ? PartnerTheme.dangerRose
                                      : PartnerTheme.primaryBlue,
                                ),
                                onPressed: _toggleVoiceSearch,
                              ),
                            ],
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: cardBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _openFilterSheet,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: (_filter != 'all' || _datePreset != 'all')
                              ? PartnerTheme.primaryBlue
                              : cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: (_filter != 'all' || _datePreset != 'all')
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.filter_list_rounded,
                              size: 18,
                              color: (_filter != 'all' || _datePreset != 'all')
                                  ? Colors.white
                                  : PartnerTheme.primaryBlue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _dateLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color:
                                    (_filter != 'all' || _datePreset != 'all')
                                    ? Colors.white
                                    : PartnerTheme.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFEA580C), Color(0xFFF59E0B)],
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
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'মোট ওয়ালেট ব্যালেন্স',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  PartnerFinanceService.formatTaka(total),
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => _openWithdrawDialog(total),
                            icon: const Icon(Icons.payments_outlined, size: 16),
                            label: const Text(
                              'উত্তোলন',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFFEA580C),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'কেনাকাটার ক্যাশব্যাক',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    PartnerFinanceService.formatTaka(
                                      cashbackSum,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'রেফারেল কমিশন',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    PartnerFinanceService.formatTaka(
                                      referralSum,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final tab in const [
                      ('all', 'সব'),
                      ('cashback', 'ক্যাশব্যাক'),
                      ('referral', 'রেফারেল'),
                      ('withdraw', 'উত্তোলন'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            onTap: () => setState(() => _filter = tab.$1),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: _filter == tab.$1
                                    ? PartnerTheme.primaryBlue
                                    : cardBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _filter == tab.$1
                                      ? PartnerTheme.primaryBlue
                                      : borderCol,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                tab.$2,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _filter == tab.$1
                                      ? Colors.white
                                      : mutedCol,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final e = filtered[i];
                final isCashback = e['type'] == 'cashback';
                final isWithdraw = e['type'] == 'withdraw';
                final amt = (e['amount'] as num?)?.toDouble() ?? 0;
                final purchaseAmt =
                    (e['purchaseAmount'] as num?)?.toDouble() ?? 0;
                final col = isWithdraw
                    ? PartnerTheme.dangerRose
                    : (isCashback
                          ? PartnerTheme.primaryEmerald
                          : const Color(0xFF7C3AED));
                return InkWell(
                  onTap: isWithdraw ? () => _showWithdrawVoucher(e) : null,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: col.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isWithdraw
                                ? Icons.payments_outlined
                                : (isCashback
                                      ? Icons.card_giftcard_rounded
                                      : Icons.group_add_rounded),
                            color: col,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e['title']?.toString() ?? '',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isWithdraw
                                    ? '${e['status'] ?? 'পেন্ডিং'} • ভাউচার দেখুন • ${e['date'] ?? ''}'
                                    : 'পণ্যের মূল্য: ${PartnerFinanceService.formatTaka(purchaseAmt)} • ${e['date'] ?? ''}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isWithdraw
                                      ? const Color(0xFFB45309)
                                      : mutedCol,
                                  fontWeight: isWithdraw
                                      ? FontWeight.w700
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${isWithdraw ? '-' : '+'}${PartnerFinanceService.formatTaka(amt)}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: col,
                          ),
                        ),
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
}

// ─────────────────────────────────────────────────────────────────────────────
// 6. PERSONAL TEAM MANAGEMENT SCREEN (৩ জেনারেশন রেফারেল টিম ও কমিশন রিপোর্ট)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalTeamManagementScreen extends StatefulWidget {
  const PersonalTeamManagementScreen({super.key});

  @override
  State<PersonalTeamManagementScreen> createState() =>
      _PersonalTeamManagementScreenState();
}

class _PersonalTeamManagementScreenState
    extends State<PersonalTeamManagementScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  int _selectedGen = 0; // 0 = সব, 1 = ১ম, 2 = ২য়, 3 = ৩য়
  String _query = '';
  String _datePreset = 'all'; // today, month, year, all, custom
  DateTimeRange? _customRange;

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ভয়েস সার্চ চালু করা যায়নি — মাইক্রোফোন অনুমতি যাচাই করুন',
            ),
          ),
        );
        return;
      }
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _query = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  String get _dateLabel {
    switch (_datePreset) {
      case 'today':
        return 'আজ';
      case 'month':
        return 'এই মাস';
      case 'year':
        return 'এই বছর';
      case 'custom':
        if (_customRange == null) return 'কাস্টম';
        final s = _customRange!.start;
        final e = _customRange!.end;
        return '${PartnerFinanceService.toBn(s.day)}/${PartnerFinanceService.toBn(s.month)} - ${PartnerFinanceService.toBn(e.day)}/${PartnerFinanceService.toBn(e.month)}';
      default:
        return 'সব সময়';
    }
  }

  void _openGenFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'জেনারেশন ক্যাটাগরি নির্বাচন করুন',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final g in const [
              (0, 'সব জেনারেশন'),
              (1, '১ম জেনারেশন'),
              (2, '২য় জেনারেশন'),
              (3, '৩য় জেনারেশন'),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  g.$2,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: _selectedGen == g.$1
                        ? FontWeight.w600
                        : FontWeight.w600,
                    color: _selectedGen == g.$1
                        ? PartnerTheme.primaryBlue
                        : null,
                  ),
                ),
                trailing: _selectedGen == g.$1
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: PartnerTheme.primaryBlue,
                      )
                    : null,
                onTap: () {
                  setState(() => _selectedGen = g.$1);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTeamCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      initialDateRange:
          _customRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      saveText: 'প্রয়োগ করুন',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _datePreset = 'custom';
      });
    }
  }

  Future<void> _export(
    List<Map<String, dynamic>> list, {
    required bool isExcel,
  }) async {
    final rows = list.map((m) {
      final g = (m['gen'] as num).toInt();
      final pAmt = (m['purchaseTotal'] as num).toDouble();
      final cAmt = (m['commission'] as num).toDouble();
      return [
        m['name'].toString(),
        m['phone'].toString(),
        _genLabel(g),
        PartnerFinanceService.formatTaka(pAmt),
        PartnerFinanceService.formatTaka(cAmt),
      ];
    }).toList();
    final sub =
        'সময়কাল: $_dateLabel • মোট সদস্য: ${PartnerFinanceService.toBn(list.length)} জন';
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'রেফারেল ম্যানেজমেন্ট রিপোর্ট (৩ জেনারেশন)',
          subtitle: sub,
          headers: const [
            'নাম',
            'ফোন',
            'জেনারেশন',
            'মোট ক্রয়',
            'প্রাপ্ত কমিশন',
          ],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'রেফারেল ম্যানেজমেন্ট রিপোর্ট (৩ জেনারেশন)',
          subtitle: sub,
          headers: const [
            'নাম',
            'ফোন',
            'জেনারেশন',
            'মোট ক্রয়',
            'প্রাপ্ত কমিশন',
          ],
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

  static const List<Map<String, dynamic>> _members = [
    {
      'name': 'রাফি আহমেদ',
      'phone': '01711-223344',
      'gen': 1,
      'joined': '১২ মার্চ ২০২৬',
      'purchaseTotal': 4500.0,
      'commissionRate': 3.0,
      'commission': 135.0,
    },
    {
      'name': 'নাসরিন আক্তার',
      'phone': '01812-556677',
      'gen': 1,
      'joined': '১৫ মার্চ ২০২৬',
      'purchaseTotal': 6200.0,
      'commissionRate': 3.0,
      'commission': 186.0,
    },
    {
      'name': 'তানিয়া ইসলাম',
      'phone': '01913-889900',
      'gen': 2,
      'joined': '১৮ মার্চ ২০২৬',
      'purchaseTotal': 3000.0,
      'commissionRate': 1.5,
      'commission': 45.0,
    },
    {
      'name': 'কামরুল হাসান',
      'phone': '01614-334455',
      'gen': 2,
      'joined': '২০ মার্চ ২০২৬',
      'purchaseTotal': 5400.0,
      'commissionRate': 1.5,
      'commission': 81.0,
    },
    {
      'name': 'সজীব হাসান',
      'phone': '01515-667788',
      'gen': 3,
      'joined': '২২ মার্চ ২০২৬',
      'purchaseTotal': 2500.0,
      'commissionRate': 1.0,
      'commission': 25.0,
    },
    {
      'name': 'মাহমুদুল করিম',
      'phone': '01716-990011',
      'gen': 3,
      'joined': '২৫ মার্চ ২০২৬',
      'purchaseTotal': 4000.0,
      'commissionRate': 1.0,
      'commission': 40.0,
    },
  ];

  String _genLabel(int g) => switch (g) {
    1 => '১ম জেনারেশন',
    2 => '২য় জেনারেশন',
    _ => '৩য় জেনারেশন',
  };

  Color _genColor(int g) => switch (g) {
    1 => PartnerTheme.primaryBlue,
    2 => const Color(0xFF0D9488),
    _ => const Color(0xFFEA580C),
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final q = _query.trim().toLowerCase();
    final filtered = _members.where((m) {
      if (_selectedGen != 0 && m['gen'] != _selectedGen) return false;
      if (q.isNotEmpty) {
        final hit =
            m['name'].toString().toLowerCase().contains(q) ||
            m['phone'].toString().toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList();

    final summaryList = _selectedGen == 0 ? _members : filtered;
    final totalCommission = summaryList.fold<double>(
      0,
      (s, m) => s + ((m['commission'] as num?)?.toDouble() ?? 0),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'রেফারেল ম্যানেজমেন্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
            onPressed: () => _export(filtered, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, size: 20),
            onPressed: () => _export(filtered, isExcel: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                // Top Network Summary Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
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
                                  _selectedGen == 0
                                      ? 'মোট সদস্য সংখ্যা'
                                      : '${_genLabel(_selectedGen)} সদস্য',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white70,
                                  ),
                                ),
                                Text(
                                  '${PartnerFinanceService.toBn(summaryList.length)} জন',
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'মোট অর্জিত কমিশন',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white70,
                                  ),
                                ),
                                Text(
                                  PartnerFinanceService.formatTaka(
                                    totalCommission,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Builder(
                        builder: (ctx) {
                          final acc = AuthService.cachedAccount;
                          final rawId = (acc?.id ?? '').replaceAll(RegExp(r'\D'), '');
                          final seq = int.tryParse(rawId) ?? 1;
                          final digits = (seq > 0 ? seq : 1).toString().padLeft(4, '0');
                          final refCode = (acc?.isPersonal ?? true) ? 'PD$digits' : 'PDM$digits';
                          final refLink = 'https://priyodeal.com/ref/$refCode';
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.card_giftcard_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'আপনার রেফারেল কোড',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: Colors.white70,
                                        ),
                                      ),
                                      Text(
                                        refCode,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: refCode));
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('রেফারেল কোড কপি হয়েছে: $refCode'),
                                        backgroundColor: PartnerTheme.primaryEmerald,
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.copy_rounded, size: 14, color: Colors.white),
                                        SizedBox(width: 4),
                                        Text(
                                          'কপি',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () {
                                    Share.share(
                                      'প্রিয়ডিল অ্যাপে অ্যাকাউন্ট খুলুন আমার রেফারেল কোড ব্যবহার করে!\nরেফারেল কোড: $refCode\nলিংক: $refLink',
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.share_rounded,
                                          size: 14,
                                          color: Color(0xFF4F46E5),
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'শেয়ার',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF4F46E5),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Date Period Tabs ABOVE Search Bar: দিন | মাস | বছর | কাস্টম
                Row(
                  children: [
                    for (final (key, label) in const [
                      ('today', 'দিন'),
                      ('month', 'মাস'),
                      ('year', 'বছর'),
                      ('custom', 'কাস্টম'),
                    ]) ...[
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            if (key == 'custom') {
                              _pickTeamCustomRange();
                            } else {
                              setState(() {
                                _datePreset = key;
                                _customRange = null;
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
                              color: _datePreset == key
                                  ? PartnerTheme.primaryBlue
                                  : cardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _datePreset == key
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
                                    color: _datePreset == key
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
                                      color: _datePreset == key
                                          ? Colors.white
                                          : null,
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
                const SizedBox(height: 8),
                // Search Bar + Voice Icon + Generation Category Filter Button
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'সদস্যের নাম বা ফোন খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_query.isNotEmpty)
                                IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                              IconButton(
                                tooltip: 'ভয়েস সার্চ',
                                icon: Icon(
                                  _isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 20,
                                  color: _isListening
                                      ? PartnerTheme.dangerRose
                                      : PartnerTheme.primaryBlue,
                                ),
                                onPressed: _toggleVoiceSearch,
                              ),
                            ],
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: cardBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _openGenFilterSheet,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: _selectedGen != 0
                              ? PartnerTheme.primaryBlue
                              : cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _selectedGen != 0
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.filter_list_rounded,
                              size: 18,
                              color: _selectedGen != 0
                                  ? Colors.white
                                  : PartnerTheme.primaryBlue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _selectedGen == 0
                                  ? 'জেনারেশন'
                                  : _genLabel(_selectedGen),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _selectedGen != 0
                                    ? Colors.white
                                    : PartnerTheme.primaryBlue,
                              ),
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
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 9),
              itemBuilder: (_, i) {
                final m = filtered[i];
                final gen = (m['gen'] as num).toInt();
                final col = _genColor(gen);
                final purchaseAmt = (m['purchaseTotal'] as num).toDouble();
                final commAmt = (m['commission'] as num).toDouble();
                return Container(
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
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: col.withValues(alpha: 0.14),
                            child: Text(
                              m['name'].toString().substring(0, 1),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: col,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m['name'].toString(),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${m['phone']} • যোগদান: ${m['joined']}',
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
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: col.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _genLabel(gen),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: col,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF151E32)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'পণ্য ক্রয় করেছে',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: mutedCol,
                                    ),
                                  ),
                                  Text(
                                    PartnerFinanceService.formatTaka(
                                      purchaseAmt,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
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
                                    'প্রাপ্ত কমিশন',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: mutedCol,
                                    ),
                                  ),
                                  Text(
                                    '+${PartnerFinanceService.formatTaka(commAmt)}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: PartnerTheme.primaryEmerald,
                                    ),
                                  ),
                                ],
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
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 7. PERSONAL INCOME & EXPENSE REPORT SCREEN (শুধু মোট আয় ও মোট ব্যয়)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalIncomeExpenseReportScreen extends StatefulWidget {
  final String initialType; // 'all', 'income', 'expense'

  const PersonalIncomeExpenseReportScreen({
    super.key,
    this.initialType = 'all',
  });

  @override
  State<PersonalIncomeExpenseReportScreen> createState() =>
      _PersonalIncomeExpenseReportScreenState();
}

class _PersonalIncomeExpenseReportScreenState
    extends State<PersonalIncomeExpenseReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _searchQuery = '';
  String _typeFilter = 'all'; // all, income, expense
  String _datePreset = 'month'; // today, month, year, all, custom
  DateTimeRange? _customRange;

  @override
  void initState() {
    super.initState();
    _typeFilter = widget.initialType;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ভয়েস সার্চ চালু করা যায়নি — মাইক্রোফোন অনুমতি যাচাই করুন',
            ),
          ),
        );
        return;
      }
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _searchQuery = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  void _openDateFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'তারিখ ফিল্টার নির্বাচন করুন',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final opt in const [
              ('today', 'আজকের হিসাব', Icons.today_rounded),
              ('month', 'এই মাসের হিসাব', Icons.calendar_month_rounded),
              ('year', 'এই বছরের হিসাব', Icons.calendar_today_rounded),
              ('all', 'সব সময়', Icons.all_inclusive_rounded),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  opt.$3,
                  color: _datePreset == opt.$1
                      ? PartnerTheme.primaryBlue
                      : Colors.grey,
                ),
                title: Text(
                  opt.$2,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: _datePreset == opt.$1
                        ? FontWeight.w600
                        : FontWeight.w600,
                    color: _datePreset == opt.$1
                        ? PartnerTheme.primaryBlue
                        : null,
                  ),
                ),
                trailing: _datePreset == opt.$1
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: PartnerTheme.primaryBlue,
                      )
                    : null,
                onTap: () {
                  setState(() {
                    _datePreset = opt.$1;
                    _customRange = null;
                  });
                  Navigator.pop(ctx);
                },
              ),
            const Divider(),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                final now = DateTime.now();
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(now.year - 3),
                  lastDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
                  initialDateRange:
                      _customRange ??
                      DateTimeRange(
                        start: DateTime(now.year, now.month, 1),
                        end: now,
                      ),
                  helpText: 'তারিখ নির্বাচন করুন',
                  saveText: 'প্রয়োগ করুন',
                );
                if (picked != null && mounted) {
                  setState(() {
                    _customRange = picked;
                    _datePreset = 'custom';
                  });
                }
              },
              icon: const Icon(Icons.date_range_rounded, size: 18),
              label: const Text(
                'কাস্টম তারিখ নির্বাচন করুন',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _matchesDate(DateTime d) {
    final now = DateTime.now();
    switch (_datePreset) {
      case 'today':
        return d.year == now.year && d.month == now.month && d.day == now.day;
      case 'month':
        return d.year == now.year && d.month == now.month;
      case 'year':
        return d.year == now.year;
      case 'custom':
        if (_customRange == null) return true;
        final s = DateTime(
          _customRange!.start.year,
          _customRange!.start.month,
          _customRange!.start.day,
        );
        final e = DateTime(
          _customRange!.end.year,
          _customRange!.end.month,
          _customRange!.end.day,
          23,
          59,
          59,
        );
        return !d.isBefore(s) && !d.isAfter(e);
      default:
        return true;
    }
  }

  String get _dateLabel {
    switch (_datePreset) {
      case 'today':
        return 'আজ';
      case 'month':
        return 'এই মাস';
      case 'year':
        return 'এই বছর';
      case 'custom':
        if (_customRange == null) return 'কাস্টম';
        final s = _customRange!.start;
        final e = _customRange!.end;
        return '${PartnerFinanceService.toBn(s.day)}/${PartnerFinanceService.toBn(s.month)} - ${PartnerFinanceService.toBn(e.day)}/${PartnerFinanceService.toBn(e.month)}';
      default:
        return 'সব সময়';
    }
  }

  Future<void> _export(
    List<LedgerTransaction> list,
    double totalIncome,
    double totalExpense, {
    required bool isExcel,
  }) async {
    final rows = list.map((t) {
      final isInc = t.type == TransactionType.cashIn;
      return [
        '${PartnerFinanceService.toBn(t.timestamp.day)}/${PartnerFinanceService.toBn(t.timestamp.month)}/${PartnerFinanceService.toBn(t.timestamp.year)}',
        t.customerName,
        t.note,
        isInc ? 'আয়' : 'ব্যয়',
        PartnerFinanceService.formatTaka(t.amount),
      ];
    }).toList();
    final sub =
        'সময়কাল: $_dateLabel • মোট আয়: ${PartnerFinanceService.formatTaka(totalIncome)} • মোট ব্যয়: ${PartnerFinanceService.formatTaka(totalExpense)}';
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'ব্যক্তিগত আয়-ব্যয় রিপোর্ট',
          subtitle: sub,
          headers: const ['তারিখ', 'খাত / নাম', 'বিবরণ', 'ধরন', 'টাকা'],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'ব্যক্তিগত আয়-ব্যয় রিপোর্ট',
          subtitle: sub,
          headers: const ['তারিখ', 'খাত / নাম', 'বিবরণ', 'ধরন', 'টাকা'],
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

  Future<void> _openAddEntryDialog({required bool defaultIncome}) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _AddPersonalIncomeExpensePage(defaultIncome: defaultIncome),
      ),
    );
    if (result == null || !mounted) return;
    final isIncome = result['isIncome'] == true;
    final amt = (result['amount'] as num?)?.toDouble() ?? 0;
    final title = '${result['title'] ?? ''}'.trim();
    final note = '${result['note'] ?? ''}'.trim();
    final accountType = '${result['accountType'] ?? 'cash'}';
    final accountId = result['accountId']?.toString();
    await PartnerFinanceService.addAccountEntry(
      accountType: accountType,
      accountId: accountId,
      title: title,
      amount: amt,
      isDeposit: isIncome,
      note: note.isEmpty ? title : note,
      category: title,
    );
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${isIncome ? 'আয়' : 'ব্যয়'} ${PartnerFinanceService.formatTaka(amt)} যুক্ত হয়েছে!',
          ),
          backgroundColor: isIncome
              ? PartnerTheme.primaryEmerald
              : PartnerTheme.primaryBlue,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final q = _searchQuery.trim().toLowerCase();
    final dateMatched = PartnerFinanceService.transactions.where((t) {
      if (!_matchesDate(t.timestamp)) return false;
      if (q.isNotEmpty) {
        final hit =
            t.customerName.toLowerCase().contains(q) ||
            t.note.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList();

    double totalIncome = 0;
    double totalExpense = 0;
    for (final t in dateMatched) {
      if (t.type == TransactionType.cashIn) {
        totalIncome += t.amount;
      } else {
        totalExpense += t.amount;
      }
    }

    final filtered = dateMatched.where((t) {
      if (_typeFilter == 'income') return t.type == TransactionType.cashIn;
      if (_typeFilter == 'expense') return t.type != TransactionType.cashIn;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _typeFilter == 'income'
              ? 'মোট আয় বিবরণী'
              : (_typeFilter == 'expense'
                    ? 'মোট ব্যয় বিবরণী'
                    : 'আয়-ব্যয় রিপোর্ট'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: _typeFilter == 'expense'
                ? 'ব্যয় যুক্ত করুন'
                : 'আয় যুক্ত করুন',
            icon: Icon(
              Icons.add_circle_outline_rounded,
              size: 22,
              color: _typeFilter == 'expense'
                  ? PartnerTheme.dangerRose
                  : PartnerTheme.primaryEmerald,
            ),
            onPressed: () =>
                _openAddEntryDialog(defaultIncome: _typeFilter != 'expense'),
          ),
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
            onPressed: () =>
                _export(filtered, totalIncome, totalExpense, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, size: 20),
            onPressed: () =>
                _export(filtered, totalIncome, totalExpense, isExcel: true),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            _openAddEntryDialog(defaultIncome: _typeFilter != 'expense'),
        backgroundColor: _typeFilter == 'expense'
            ? PartnerTheme.dangerRose
            : PartnerTheme.primaryEmerald,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          _typeFilter == 'expense' ? 'ব্যয় যুক্ত করুন' : 'আয় যুক্ত করুন',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Column(
              children: [
                // Top Search Bar + Voice Search Icon + Date Filter Button on the side
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'আয় বা ব্যয় খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_searchQuery.isNotEmpty)
                                IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                              IconButton(
                                tooltip: 'ভয়েস সার্চ',
                                icon: Icon(
                                  _isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 20,
                                  color: _isListening
                                      ? PartnerTheme.dangerRose
                                      : PartnerTheme.primaryBlue,
                                ),
                                onPressed: _toggleVoiceSearch,
                              ),
                            ],
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: cardBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _openDateFilterSheet,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: PartnerTheme.primaryBlue,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.filter_list_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _dateLabel,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // ONLY 2 Focused Summary Cards: মোট আয় (পেলাম) & মোট ব্যয় (খরচ)
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? PartnerTheme.primaryEmerald.withValues(
                                  alpha: 0.14,
                                )
                              : const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: PartnerTheme.primaryEmerald.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.south_west_rounded,
                                  size: 15,
                                  color: PartnerTheme.primaryEmerald,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'মোট আয় (পেলাম)',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              PartnerFinanceService.formatTaka(totalIncome),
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
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? PartnerTheme.dangerRose.withValues(alpha: 0.14)
                              : const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: PartnerTheme.dangerRose.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.north_east_rounded,
                                  size: 15,
                                  color: PartnerTheme.dangerRose,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'মোট ব্যয় (খরচ)',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: PartnerTheme.dangerRose,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              PartnerFinanceService.formatTaka(totalExpense),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.dangerRose,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Type Filter Row: সব | আয় | ব্যয়
                Row(
                  children: [
                    for (final tab in const [
                      ('all', 'সব'),
                      ('income', 'আয়'),
                      ('expense', 'ব্যয়'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            onTap: () => setState(() => _typeFilter = tab.$1),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: _typeFilter == tab.$1
                                    ? PartnerTheme.primaryBlue
                                    : cardBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _typeFilter == tab.$1
                                      ? PartnerTheme.primaryBlue
                                      : borderCol,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                tab.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _typeFilter == tab.$1
                                      ? Colors.white
                                      : mutedCol,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'এই সময়কালে কোনো আয়-ব্যয় পাওয়া যায়নি',
                      style: TextStyle(fontSize: 13, color: mutedCol),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final t = filtered[i];
                      final isInc = t.type == TransactionType.cashIn;
                      final col = isInc
                          ? PartnerTheme.primaryEmerald
                          : PartnerTheme.dangerRose;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: col.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isInc
                                    ? Icons.south_west_rounded
                                    : Icons.north_east_rounded,
                                size: 18,
                                color: col,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.customerName,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${t.note} • ${PartnerFinanceService.toBn(t.timestamp.day)}/${PartnerFinanceService.toBn(t.timestamp.month)}/${PartnerFinanceService.toBn(t.timestamp.year)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: mutedCol,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${isInc ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: col,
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

// ─────────────────────────────────────────────────────────────────────────────
// 8. PERSONAL SAVINGS STORE & REPORT SCREEN (শুধু সঞ্চয়ের জমার হিসাব, সার্চ ও ডাউনলোড)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalSavingsStore {
  static const String _key = 'personal_savings_entries_v1';

  static Future<List<Map<String, dynamic>>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<void> save(List<Map<String, dynamic>> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(list));
    } catch (_) {}
  }

  static Future<double> totalDeposited() async {
    final list = await load();
    double sum = 0;
    for (final e in list) {
      sum += (e['amount'] as num?)?.toDouble() ?? 0;
    }
    return sum;
  }

  static Future<void> addDeposit({
    required String title,
    required double amount,
    required String note,
  }) async {
    final list = await load();
    final now = DateTime.now();
    list.insert(0, {
      'id': 'SAV-${now.millisecondsSinceEpoch.toString().substring(7)}',
      'title': title,
      'amount': amount,
      'note': note,
      'date':
          '${PartnerFinanceService.toBn(now.day)}/${PartnerFinanceService.toBn(now.month)}/${PartnerFinanceService.toBn(now.year)}',
    });
    await save(list);
  }
}

class PersonalSavingsScreen extends StatefulWidget {
  const PersonalSavingsScreen({super.key});

  @override
  State<PersonalSavingsScreen> createState() => _PersonalSavingsScreenState();
}

class _PersonalSavingsScreenState extends State<PersonalSavingsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _searchQuery = '';
  List<Map<String, dynamic>> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await PersonalSavingsStore.load();
    if (mounted) setState(() => _entries = list);
  }

  Future<void> _toggleVoice() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) return;
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _searchQuery = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  Future<void> _openAddDepositDialog() async {
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'সঞ্চয় জমা দিন',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'সঞ্চয়ের খাত (যেমন: মাসিক সঞ্চয়, ব্যাংক DPS)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'জমার পরিমাণ (৳)',
                prefixText: '৳ ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(
                labelText: 'নোট (ঐচ্ছিক)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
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
              final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              Navigator.pop(ctx, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            child: const Text('জমা দিন'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
      final title = titleCtrl.text.trim().isEmpty
          ? 'মাসিক সঞ্চয়'
          : titleCtrl.text.trim();
      await PersonalSavingsStore.addDeposit(
        title: title,
        amount: amt,
        note: noteCtrl.text.trim(),
      );
      await PersonalBudgetStore.refreshSavingsCache();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'সঞ্চয়ে ${PartnerFinanceService.formatTaka(amt)} জমা হয়েছে!',
            ),
            backgroundColor: PartnerTheme.primaryEmerald,
          ),
        );
      }
    }
    titleCtrl.dispose();
    amtCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _export(
    List<Map<String, dynamic>> list,
    double total, {
    required bool isExcel,
  }) async {
    final rows = list.map((e) {
      final amt = (e['amount'] as num?)?.toDouble() ?? 0;
      return [
        e['date']?.toString() ?? '',
        e['title']?.toString() ?? '',
        e['note']?.toString() ?? '',
        PartnerFinanceService.formatTaka(amt),
      ];
    }).toList();
    final sub = 'মোট সঞ্চয় জমা: ${PartnerFinanceService.formatTaka(total)}';
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'ব্যক্তিগত সঞ্চয় রিপোর্ট',
          subtitle: sub,
          headers: const ['তারিখ', 'খাত', 'নোট', 'জমার পরিমাণ'],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'ব্যক্তিগত সঞ্চয় রিপোর্ট',
          subtitle: sub,
          headers: const ['তারিখ', 'খাত', 'নোট', 'জমার পরিমাণ'],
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
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final total = _entries.fold<double>(
      0,
      (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
    );
    final qLow = _searchQuery.trim().toLowerCase();
    final filtered = qLow.isEmpty
        ? _entries
        : _entries.where((e) {
            final hay =
                '${e['title'] ?? ''} ${e['note'] ?? ''} ${e['date'] ?? ''}'
                    .toLowerCase();
            return hay.contains(qLow);
          }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'সঞ্চয় ও সঞ্চয় রিপোর্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
            onPressed: () => _export(filtered, total, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, size: 20),
            onPressed: () => _export(filtered, total, isExcel: true),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddDepositDialog,
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'সঞ্চয় জমা দিন',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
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
                      const Text(
                        'মোট সঞ্চয় জমা',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        PartnerFinanceService.formatTaka(total),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'সঞ্চয় খাত বা তারিখ খুঁজুন...',
                    hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchQuery.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 17),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                        IconButton(
                          tooltip: 'ভয়েস সার্চ',
                          icon: Icon(
                            _isListening
                                ? Icons.mic_rounded
                                : Icons.mic_none_rounded,
                            size: 20,
                            color: _isListening
                                ? PartnerTheme.dangerRose
                                : PartnerTheme.primaryBlue,
                          ),
                          onPressed: _toggleVoice,
                        ),
                      ],
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderCol),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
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
                    child: Text(
                      'এখনো কোনো সঞ্চয় জমা করা হয়নি',
                      style: TextStyle(fontSize: 13, color: mutedCol),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 84),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final e = filtered[i];
                      final amt = (e['amount'] as num?)?.toDouble() ?? 0;
                      return Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488)
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.savings_outlined,
                                color: Color(0xFF0D9488),
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    e['title']?.toString() ?? '',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${e['date'] ?? ''}${(e['note'] ?? '').toString().isNotEmpty ? ' • ${e['note']}' : ''}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '+${PartnerFinanceService.formatTaka(amt)}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0D9488),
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

typedef _AddPersonalIncomeExpensePage = PersonalIncomeExpenseAddScreen;

class PersonalIncomeExpenseAddScreen extends StatefulWidget {
  final bool defaultIncome;
  final bool saveDirectly;

  const PersonalIncomeExpenseAddScreen({
    super.key,
    required this.defaultIncome,
    this.saveDirectly = false,
  });

  @override
  State<PersonalIncomeExpenseAddScreen> createState() =>
      _PersonalIncomeExpenseAddScreenState();
}

class _PersonalIncomeExpenseAddScreenState
    extends State<PersonalIncomeExpenseAddScreen> {
  static const List<String> _defaultIncomeCategories = [
    'বেতন',
    'ব্যবসায়িক আয়',
    'বোনাস ও ইনসেনটিভ',
    'রেফারেল কমিশন',
    'ফ্রিল্যান্সিং',
    'বাসা ভাড়া আয়',
    'উপহার ও অন্যান্য আয়',
  ];

  static const List<String> _defaultExpenseCategories = [
    'বাজার ও খাবার',
    'বাসা ভাড়া',
    'বিদ্যুৎ ও গ্যাস বিল',
    'মোবাইল ও ইন্টারনেট',
    'যাতায়াত ও পরিবহন',
    'চিকিৎসা ও ওষুধ',
    'শিক্ষা ও টিউশন',
    'কেনাকাটা ও পোশাক',
    'পরিবার ও আপ্যায়ন',
    'অন্যান্য খরচ',
  ];

  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late bool _isIncome;
  String _accountType = 'cash'; // cash, bank, mfs
  PaymentAccount? _selectedAccount;
  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = '';
  bool _saving = false;

  final List<String> _customIncomeCats = [];
  final List<String> _customExpenseCats = [];

  List<String> get _activeCategories {
    if (_isIncome) {
      return [
        ..._customIncomeCats,
        ..._defaultIncomeCategories
            .where((c) => !_customIncomeCats.contains(c)),
      ];
    }
    final apiCats = PartnerFinanceService.expenseCategoryNames;
    final base = apiCats.isNotEmpty
        ? {...apiCats, ..._defaultExpenseCategories}.toList()
        : _defaultExpenseCategories;
    return [
      ..._customExpenseCats,
      ...base.where((c) => !_customExpenseCats.contains(c)),
    ];
  }

  @override
  void initState() {
    super.initState();
    _isIncome = widget.defaultIncome;
    _selectedCategory = _activeCategories.first;
    _loadCustomCats();
  }

  Future<void> _loadCustomCats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final inc = prefs.getStringList('personal_income_categories_v1') ?? [];
      final exp = prefs.getStringList('personal_expense_categories_v1') ?? [];
      if (!mounted) return;
      setState(() {
        _customIncomeCats
          ..clear()
          ..addAll(inc);
        _customExpenseCats
          ..clear()
          ..addAll(exp);
      });
    } catch (_) {}
  }

  Future<void> _saveCustomCats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'personal_income_categories_v1', _customIncomeCats);
      await prefs.setStringList(
          'personal_expense_categories_v1', _customExpenseCats);
    } catch (_) {}
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _selectProvider(String type) async {
    if (type == 'cash') {
      setState(() {
        _accountType = 'cash';
        _selectedAccount = null;
      });
      return;
    }
    setState(() {
      _accountType = type;
      if (_selectedAccount?.type != type) _selectedAccount = null;
    });
    final picked = await showPaymentAccountPicker(
      context: context,
      providerType: type,
      currentSelection: _selectedAccount,
    );
    if (picked != null && mounted) {
      setState(() => _selectedAccount = picked);
    }
  }

  Future<void> _openCategoryPicker() async {
    String query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final bg = isDark ? const Color(0xFF111C33) : Colors.white;
          final borderCol =
              isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
          final cats = _activeCategories
              .where((c) =>
                  query.isEmpty ||
                  c.toLowerCase().contains(query.toLowerCase()))
              .toList();
          return Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isIncome
                            ? 'আয়ের ক্যাটাগরি নির্বাচন'
                            : 'খরচের ক্যাটাগরি নির্বাচন',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final ctrl = TextEditingController();
                        final added = await showDialog<String>(
                          context: ctx,
                          builder: (dCtx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            title: Text(
                              _isIncome ? 'নতুন আয়ের খাত' : 'নতুন খরচের খাত',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            content: TextField(
                              controller: ctrl,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: 'খাতের নাম লিখুন...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dCtx),
                                child: const Text('বাতিল'),
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  final v = ctrl.text.trim();
                                  if (v.isNotEmpty) Navigator.pop(dCtx, v);
                                },
                                child: const Text('যুক্ত করুন'),
                              ),
                            ],
                          ),
                        );
                        ctrl.dispose();
                        if (added != null && added.isNotEmpty) {
                          setState(() {
                            if (_isIncome) {
                              if (!_customIncomeCats.contains(added)) {
                                _customIncomeCats.insert(0, added);
                              }
                            } else {
                              if (!_customExpenseCats.contains(added)) {
                                _customExpenseCats.insert(0, added);
                              }
                            }
                            _selectedCategory = added;
                          });
                          await _saveCustomCats();
                          if (ctx.mounted) Navigator.pop(ctx);
                        }
                      },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text(
                        'নতুন খাত',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PartnerTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (v) => setSheet(() => query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'ক্যাটাগরি খুঁজুন...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFF1F5F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.42,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: cats.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final c = cats[i];
                      final sel = c == _selectedCategory;
                      return ListTile(
                        dense: true,
                        title: Text(
                          c,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                            color: sel ? PartnerTheme.primaryBlue : null,
                          ),
                        ),
                        trailing: sel
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: PartnerTheme.primaryBlue,
                                size: 20,
                              )
                            : null,
                        onTap: () {
                          setState(() => _selectedCategory = c);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সঠিক টাকার পরিমাণ লিখুন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    if (_accountType != 'cash' && _selectedAccount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _accountType == 'bank'
                ? 'অনুগ্রহ করে ব্যাংক অ্যাকাউন্ট নির্বাচন করুন'
                : 'অনুগ্রহ করে বিকাশ / নগদ অ্যাকাউন্ট নির্বাচন করুন',
          ),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }

    final cat = _selectedCategory.trim().isEmpty
        ? (_isIncome ? 'ব্যক্তিগত আয়' : 'ব্যক্তিগত খরচ')
        : _selectedCategory.trim();
    final note = _noteCtrl.text.trim();
    final title = note.isEmpty ? cat : '$cat — $note';

    if (widget.saveDirectly) {
      setState(() => _saving = true);
      final ok = await PartnerFinanceService.addAccountEntry(
        accountType: _accountType,
        accountId: _accountType == 'cash' ? null : _selectedAccount?.id,
        title: title,
        amount: amt,
        isDeposit: _isIncome,
        note: note.isEmpty ? 'খাত: $cat' : note,
        category: cat,
      );
      if (!mounted) return;
      setState(() => _saving = false);
      if (!ok) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isIncome
                ? '${PartnerFinanceService.formatTaka(amt)} আয় সংরক্ষণ হয়েছে!'
                : '${PartnerFinanceService.formatTaka(amt)} খরচ সংরক্ষণ হয়েছে!',
          ),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
      Navigator.of(context).pop(true);
      return;
    }

    Navigator.of(context).pop(<String, dynamic>{
      'isIncome': _isIncome,
      'amount': amt,
      'title': title,
      'note': note,
      'accountType': _accountType,
      'accountId': _accountType == 'cash' ? null : _selectedAccount?.id,
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final surfaceBg =
        isDark ? const Color(0xFF0D1526) : const Color(0xFFF5F7FB);
    final accent =
        _isIncome ? PartnerTheme.primaryEmerald : PartnerTheme.dangerRose;

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        title: Text(
          _isIncome ? 'আয় যুক্ত করুন' : 'খরচ যুক্ত করুন',
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Income / Expense Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() {
                              _isIncome = true;
                              _selectedCategory = _activeCategories.first;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _isIncome
                                    ? PartnerTheme.primaryEmerald
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'আয় (পেলাম)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _isIncome ? Colors.white : mutedCol,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() {
                              _isIncome = false;
                              _selectedCategory = _activeCategories.first;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: !_isIncome
                                    ? PartnerTheme.dangerRose
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'ব্যয় (খরচ)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: !_isIncome ? Colors.white : mutedCol,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 1. Hero Centered Amount + Date Card (Matching Home Expense Model)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Text(
                                  'পরিমাণ',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  ' *',
                                  style: TextStyle(
                                    color: PartnerTheme.dangerRose,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.primaryBlue
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_rounded,
                                      size: 13,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _formatDate(_selectedDate),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: PartnerTheme.primaryBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF151E32)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderCol),
                          ),
                          child: TextField(
                            controller: _amtCtrl,
                            autofocus: true,
                            textAlign: TextAlign.center,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                            decoration: InputDecoration(
                              hintText: '৳ ০',
                              hintStyle: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                color: mutedCol.withValues(alpha: 0.45),
                              ),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Account Selector Card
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
                        const Text(
                          'অ্যাকাউন্ট নির্বাচন করুন *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            for (final opt in const [
                              ('cash', 'ক্যাশ', Icons.payments_outlined),
                              ('bank', 'ব্যাংক', Icons.account_balance_outlined),
                              ('mfs', 'বিকাশ / নগদ', Icons.phone_android_rounded),
                            ]) ...[
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _selectProvider(opt.$1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _accountType == opt.$1
                                          ? PartnerTheme.primaryBlue
                                          : surfaceBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _accountType == opt.$1
                                            ? PartnerTheme.primaryBlue
                                            : borderCol,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          opt.$3,
                                          size: 18,
                                          color: _accountType == opt.$1
                                              ? Colors.white
                                              : PartnerTheme.primaryBlue,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          opt.$2,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: _accountType == opt.$1
                                                ? Colors.white
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (opt.$1 != 'mfs') const SizedBox(width: 8),
                            ],
                          ],
                        ),
                        if (_accountType != 'cash') ...[
                          const SizedBox(height: 10),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _selectProvider(_accountType),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: PartnerTheme.primaryBlue
                                    .withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: PartnerTheme.primaryBlue
                                      .withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  if (_selectedAccount != null)
                                    buildAccountBrandLogo(
                                      _selectedAccount!,
                                      _accountType == 'bank',
                                      size: 36,
                                    )
                                  else
                                    Icon(
                                      _accountType == 'bank'
                                          ? Icons.account_balance_outlined
                                          : Icons.phone_android_rounded,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _selectedAccount != null
                                              ? _selectedAccount!.name
                                              : (_accountType == 'bank'
                                                  ? 'সেভ করা ব্যাংক নির্বাচন করুন'
                                                  : 'সেভ করা বিকাশ / নগদ নির্বাচন করুন'),
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: PartnerTheme.primaryBlue,
                                          ),
                                        ),
                                        if (_selectedAccount != null)
                                          Text(
                                            'ব্যালেন্স: ${PartnerFinanceService.formatTaka(_selectedAccount!.balance)}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF16A34A),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 3. Category Picker + Note Card (আয় / ব্যয় ক্যাটাগরি)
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
                        Text(
                          _isIncome ? 'আয়ের খাত / ক্যাটাগরি *' : 'খরচের খাত / ক্যাটাগরি *',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: _openCategoryPicker,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderCol),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.category_outlined,
                                  size: 19,
                                  color: accent,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _selectedCategory,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: mutedCol,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteCtrl,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: 'নোট / বিবরণ (ঐচ্ছিক)',
                            filled: true,
                            fillColor: surfaceBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: borderCol),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: borderCol),
                            ),
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    _isIncome ? 'আয় সংরক্ষণ করুন' : 'ব্যয় সংরক্ষণ করুন',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _DoctorProfileDetailPage extends StatefulWidget {
  final Map<String, String> doctor;
  final VoidCallback onBook;

  const _DoctorProfileDetailPage({
    required this.doctor,
    required this.onBook,
  });

  @override
  State<_DoctorProfileDetailPage> createState() =>
      _DoctorProfileDetailPageState();
}

class _DoctorProfileDetailPageState extends State<_DoctorProfileDetailPage> {
  List<Map<String, dynamic>> _reviews = [];

  String get _reviewKey =>
      'doctor_reviews_v1_${widget.doctor['name']?.hashCode ?? 0}';

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_reviewKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = (jsonDecode(raw) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (mounted) setState(() => _reviews = decoded);
        return;
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _reviews = [
          {
            'author': 'মাহমুদ হাসান',
            'rating': 5,
            'comment': 'খুবই যত্নসহকারে রোগী দেখেন এবং সময়মতো সিরিয়াল মেইনটেইন হয়।',
            'date': '২৮ ডিসে ২০২৬',
          },
          {
            'author': 'নুসরাত জাহান',
            'rating': 5,
            'comment': 'চেম্বার পরিবেশ সুন্দর এবং প্রেসক্রিপশন খুব স্পষ্ট।',
            'date': '২০ ডিসে ২০২৬',
          },
        ];
      });
    }
  }

  Future<void> _addReview() async {
    final ctrl = TextEditingController();
    int rating = 5;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'ডাক্তার সম্পর্কে রিভিউ দিন',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    icon: Icon(
                      i < rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 30,
                    ),
                    onPressed: () => setDlg(() => rating = i + 1),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'আপনার অভিজ্ঞতা লিখুন...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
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
              child: const Text('জমা দিন'),
            ),
          ],
        ),
      ),
    );
    final comment = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || comment.isEmpty) return;
    final author = AuthService.cachedAccount?.name.trim().isNotEmpty == true
        ? AuthService.cachedAccount!.name.trim()
        : 'রোগী';
    final entry = {
      'author': author,
      'rating': rating,
      'comment': comment,
      'date': PartnerFinanceService.formatBnDate(DateTime.now()),
    };
    setState(() => _reviews.insert(0, entry));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_reviewKey, jsonEncode(_reviews));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final doc = widget.doctor;
    final avgRating = _reviews.isEmpty
        ? 4.9
        : _reviews.fold<double>(
              0,
              (s, r) => s + ((r['rating'] as num?)?.toDouble() ?? 5),
            ) /
            _reviews.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ডাক্তারের প্রোফাইল',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Profile Hero Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  child: const Icon(
                    Icons.person_rounded,
                    size: 38,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc['name'] ?? '',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if ((doc['degree'] ?? '').isNotEmpty)
                        Text(
                          doc['degree']!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFDBEAFE),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      const SizedBox(height: 3),
                      Text(
                        doc['specialty'] ?? '',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFFFEF08A),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${avgRating.toStringAsFixed(1)} (${PartnerFinanceService.toBn(_reviews.length)} রিভিউ)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Details & Chamber Card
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
                const Text(
                  'চেম্বার ও বিস্তারিত তথ্য',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _infoLine(
                  Icons.local_hospital_outlined,
                  'চেম্বার',
                  doc['chamber'] ?? '-',
                  mutedCol,
                ),
                _infoLine(
                  Icons.schedule_rounded,
                  'রোগী দেখার সময়',
                  doc['time'] ?? '-',
                  mutedCol,
                ),
                _infoLine(
                  Icons.payments_outlined,
                  'ভিজিট ফি',
                  '৳${doc['fee'] ?? '0'}',
                  mutedCol,
                ),
                _infoLine(
                  Icons.location_on_outlined,
                  'এলাকা',
                  doc['location'] ?? AppLocationStore.shortLabel,
                  mutedCol,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Reviews Section
          Row(
            children: [
              const Expanded(
                child: Text(
                  'রোগীদের রিভিউ ও মতামত',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: _addReview,
                icon: const Icon(Icons.rate_review_outlined, size: 17),
                label: const Text('রিভিউ দিন'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ..._reviews.map(
            (r) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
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
                      Expanded(
                        child: Text(
                          '${r['author'] ?? 'রোগী'}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(
                          (r['rating'] as num?)?.toInt() ?? 5,
                          (_) => const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: Colors.amber,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${r['comment'] ?? ''}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${r['date'] ?? ''}',
                    style: TextStyle(fontSize: 10.5, color: mutedCol),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onBook();
              },
              icon: const Icon(Icons.calendar_month_rounded),
              label: const Text(
                'সিরিয়াল বুক করুন',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: PartnerTheme.primaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoLine(IconData icon, String label, String val, Color mutedCol) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 17, color: PartnerTheme.primaryBlue),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 12.5,
              color: mutedCol,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              val,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


Future<void> _showTransactionVoucherDialog(
  BuildContext context, {
  required String title,
  required String txId,
  required double amount,
  required List<(String, String)> rows,
  VoidCallback? onPdf,
  VoidCallback? onShare,
}) {
  final voucherKey = GlobalKey();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: InkWell(
                onTap: () => Navigator.pop(ctx),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ),
            RepaintBoundary(
              key: voucherKey,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: PartnerTheme.primaryBlue.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Image.asset(
                        'assets/images/app_logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'PriyoDeal',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: PartnerTheme.primaryBlue,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: txId));
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text('ট্রানজেকশন আইডি কপি হয়েছে: $txId'),
                            backgroundColor: PartnerTheme.primaryEmerald,
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'TXN: $txId',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w400,
                                color: Color(0xFF4F46E5),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.copy_rounded,
                              size: 13,
                              color: Color(0xFF4F46E5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (amount > 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        PartnerFinanceService.formatTaka(amount),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w500,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ],
                    const Divider(height: 20),
                    ...rows.map(
                      (r) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${r.$1}: ',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                r.$2,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF0F172A),
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  final boundary = voucherKey.currentContext?.findRenderObject()
                      as RenderRepaintBoundary?;
                  if (boundary != null) {
                    final ui.Image img = await boundary.toImage(
                      pixelRatio: 2.5,
                    );
                    final byteData = await img.toByteData(
                      format: ui.ImageByteFormat.png,
                    );
                    if (byteData != null) {
                      final saved = await ReportExport.saveImageAsPdfToDownloads(
                        pngBytes: byteData.buffer.asUint8List(),
                        filePrefix: 'voucher-$txId',
                      );
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(
                              'ভাউচার PDF ডাউনলোড হয়েছে (${saved.path.split('/').last})',
                            ),
                            backgroundColor: PartnerTheme.primaryEmerald,
                          ),
                        );
                      }
                      return;
                    }
                  }
                  final saved = await ReportExport.savePdfToDownloads(
                    title: title,
                    subtitle: 'Transaction ID: $txId',
                    headers: const ['বিবরণ', 'তথ্য'],
                    rows: rows.map((r) => [r.$1, r.$2]).toList(),
                    totals: amount > 0
                        ? ['সর্বমোট: ${PartnerFinanceService.formatTaka(amount)}']
                        : const [],
                    filePrefix: 'voucher-$txId',
                  );
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(
                          'ভাউচার PDF ডাউনলোড হয়েছে (${saved.path.split('/').last})',
                        ),
                        backgroundColor: PartnerTheme.primaryEmerald,
                      ),
                    );
                  }
                } catch (_) {
                  await ReportExport.sharePdf(
                    title: title,
                    subtitle: 'Transaction ID: $txId',
                    headers: const ['বিবরণ', 'তথ্য'],
                    rows: rows.map((r) => [r.$1, r.$2]).toList(),
                    totals: amount > 0
                        ? ['সর্বমোট: ${PartnerFinanceService.formatTaka(amount)}']
                        : const [],
                    filePrefix: 'voucher-$txId',
                  );
                }
              },
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('ডাউনলোড', style: TextStyle(fontSize: 12)),
            ),
            TextButton.icon(
              onPressed: () {
                if (onShare != null) {
                  Navigator.pop(ctx);
                  onShare();
                  return;
                }
                final buf = StringBuffer()
                  ..writeln(title)
                  ..writeln('Transaction ID: $txId');
                for (final r in rows) {
                  buf.writeln('${r.$1}: ${r.$2}');
                }
                if (amount > 0) {
                  buf.writeln(
                    'মোট: ${PartnerFinanceService.formatTaka(amount)}',
                  );
                }
                SharePlus.instance.share(ShareParams(text: buf.toString()));
              },
              icon: const Icon(Icons.share_rounded, size: 16),
              label: const Text('শেয়ার', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ],
    ),
  );
}


class _PersonalCartStore {
  static final ValueNotifier<List<({BusinessProduct product, int qty})>> items =
      ValueNotifier<List<({BusinessProduct product, int qty})>>([]);

  static void add(BusinessProduct product, {int qty = 1}) {
    final list = List<({BusinessProduct product, int qty})>.from(items.value);
    final idx = list.indexWhere((e) => e.product.id == product.id);
    if (idx >= 0) {
      list[idx] = (product: list[idx].product, qty: list[idx].qty + qty);
    } else {
      list.add((product: product, qty: qty));
    }
    items.value = list;
  }

  static void clear() {
    items.value = [];
  }
}

class _PersonalProductDetailPage extends StatefulWidget {
  final BusinessProduct product;
  final String shopName;
  final List<BusinessProduct> catalogProducts;

  const _PersonalProductDetailPage({
    required this.product,
    required this.shopName,
    required this.catalogProducts,
  });

  @override
  State<_PersonalProductDetailPage> createState() =>
      _PersonalProductDetailPageState();
}

class _PersonalProductDetailPageState
    extends State<_PersonalProductDetailPage> {
  int _qty = 1;

  Future<void> _goToCheckout({bool includeCurrentIfNotInCart = true}) async {
    final cart = List<({BusinessProduct product, int qty})>.from(
      _PersonalCartStore.items.value,
    );
    if (includeCurrentIfNotInCart) {
      final idx = cart.indexWhere((e) => e.product.id == widget.product.id);
      if (idx >= 0) {
        cart[idx] = (product: widget.product, qty: cart[idx].qty);
      } else {
        cart.insert(0, (product: widget.product, qty: _qty));
      }
    }
    if (cart.isEmpty) {
      cart.add((product: widget.product, qty: _qty));
    }
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _PersonalOrderConfirmPage(
          initialProduct: cart.first.product,
          initialCart: cart,
          shopName: widget.shopName,
          catalogProducts: widget.catalogProducts,
        ),
      ),
    );
    if (res != null && mounted) {
      Navigator.of(context).pop(res);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final imgPath = (p.imageAsset != null && p.imageAsset!.isNotEmpty)
        ? p.imageAsset!
        : PartnerFinanceService.defaultImageForProduct(p.name, p.category);
    final subtotal = p.sellPrice * _qty;
    final cashback = subtotal * 0.02;

    Widget infoRow(String label, String value) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Text(
                label,
                style: TextStyle(fontSize: 12.5, color: mutedCol),
              ),
            ),
            Expanded(
              flex: 6,
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'পণ্যের বিস্তারিত',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          ValueListenableBuilder<List<({BusinessProduct product, int qty})>>(
            valueListenable: _PersonalCartStore.items,
            builder: (_, cartItems, _) {
              final count = cartItems.fold<int>(0, (s, e) => s + e.qty);
              return IconButton(
                tooltip: 'কার্ট দেখুন',
                onPressed: () {
                  if (cartItems.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('আপনার কার্টে এখনো কোনো পণ্য নেই'),
                      ),
                    );
                    return;
                  }
                  _goToCheckout(includeCurrentIfNotInCart: false);
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.shopping_cart_outlined, size: 22),
                    if (count > 0)
                      Positioned(
                        right: -5,
                        top: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: PartnerTheme.dangerRose,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          child: Text(
                            PartnerFinanceService.toBnDigits(count),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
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
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          // Product Hero Image
          Container(
            height: 230,
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: ProductImageThumb(imagePath: imgPath),
            ),
          ),
          const SizedBox(height: 14),
          // Title, Price & Cashback Card
          Container(
            padding: const EdgeInsets.all(14),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        p.category.isNotEmpty ? p.category : 'সাধারণ পণ্য',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryEmerald.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        p.stock > 0
                            ? 'স্টকে আছে (${PartnerFinanceService.toBn(p.stock)} ${p.unit})'
                            : 'স্টকে আছে',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final orderRes = await Navigator.of(context)
                        .push<Map<String, dynamic>>(
                          MaterialPageRoute(
                            builder: (_) => _PersonalShopProfilePage(
                              shopName: widget.shopName,
                              catalogProducts: widget.catalogProducts,
                            ),
                          ),
                        );
                    if (orderRes != null && context.mounted) {
                      Navigator.of(context).pop(orderRes);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: PartnerTheme.primaryBlue.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            size: 17,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.shopName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'দোকানের প্রোফাইল ও সব পণ্য দেখুন',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: mutedCol,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(
                              alpha: 0.15,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.star_rounded,
                                size: 14,
                                color: Color(0xFFD97706),
                              ),
                              SizedBox(width: 2),
                              Text(
                                '৪.৮',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      PartnerFinanceService.formatTaka(p.sellPrice),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryEmerald.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(p.sellPrice * 0.02)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),
                // Quantity Selector
                Row(
                  children: [
                    const Text(
                      'পরিমাণ নির্বাচন করুন',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: borderCol),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _qty > 1
                                ? () => setState(() => _qty--)
                                : null,
                            icon: const Icon(Icons.remove_rounded, size: 18),
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            padding: EdgeInsets.zero,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              PartnerFinanceService.toBn(_qty),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _qty++),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'মোট ক্রয়মূল্য: ${PartnerFinanceService.formatTaka(subtotal)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'মোট ক্যাশব্যাক: ${PartnerFinanceService.formatTaka(cashback)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PartnerTheme.primaryEmerald,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Detailed Specifications Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'পণ্যের বিস্তারিত তথ্য',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                infoRow('পণ্যের নাম', p.name),
                const Divider(height: 1),
                infoRow(
                  'ক্যাটাগরি',
                  p.category.isNotEmpty ? p.category : 'সাধারণ',
                ),
                const Divider(height: 1),
                infoRow(
                  'ব্র্যান্ড',
                  p.brand.isNotEmpty ? p.brand : 'PriyoDeal',
                ),
                const Divider(height: 1),
                infoRow('একক', p.unit.isNotEmpty ? p.unit : 'পিস'),
                const Divider(height: 1),
                infoRow('পণ্য কোড', p.sku.isNotEmpty ? p.sku : p.id),
                const Divider(height: 1),
                infoRow('দোকান', widget.shopName),
                const Divider(height: 1),
                infoRow('রিটার্ন ও সুবিধা', 'অরিজিনাল পণ্য ও সহজ রিটার্ন'),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: borderCol)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    _PersonalCartStore.add(p, qty: _qty);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${p.name} (${PartnerFinanceService.toBn(_qty)}টি) কার্টে যুক্ত হয়েছে!',
                        ),
                        backgroundColor: PartnerTheme.primaryEmerald,
                        action: SnackBarAction(
                          label: 'কার্ট দেখুন',
                          textColor: Colors.white,
                          onPressed: () =>
                              _goToCheckout(includeCurrentIfNotInCart: false),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: const Text(
                    'কার্টে যোগ করুন',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PartnerTheme.primaryBlue,
                    side: const BorderSide(
                      color: PartnerTheme.primaryBlue,
                      width: 1.4,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () =>
                      _goToCheckout(includeCurrentIfNotInCart: true),
                  icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                  label: const Text(
                    'অর্ডার করুন',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PartnerTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonalShopProfilePage extends StatefulWidget {
  final String shopName;
  final List<BusinessProduct> catalogProducts;

  const _PersonalShopProfilePage({
    required this.shopName,
    required this.catalogProducts,
  });

  @override
  State<_PersonalShopProfilePage> createState() =>
      _PersonalShopProfilePageState();
}

class _PersonalShopProfilePageState extends State<_PersonalShopProfilePage> {
  final List<Map<String, dynamic>> _reviews = [
    {
      'name': 'রাকিবুল হাসান',
      'rating': 5,
      'comment': 'পণ্যের মান খুব ভালো এবং ডেলিভারি অনেক দ্রুত ছিল।',
      'date': 'গতকাল',
    },
    {
      'name': 'সুমাইয়া আক্তার',
      'rating': 5,
      'comment': 'অরিজিনাল পণ্য পেয়েছি, সাথে ক্যাশব্যাকও তাৎক্ষণিক যুক্ত হয়েছে!',
      'date': '৩ দিন আগে',
    },
    {
      'name': 'তানভীর আহমেদ',
      'rating': 4,
      'comment': 'প্যাকেজিং সুন্দর ছিল, ব্যবহার ভালো লেগেছে।',
      'date': '১ সপ্তাহ আগে',
    },
  ];

  double get _avgRating {
    if (_reviews.isEmpty) return 4.8;
    final sum = _reviews.fold<int>(
      0,
      (s, r) => s + ((r['rating'] as num?)?.toInt() ?? 5),
    );
    return sum / _reviews.length;
  }

  Future<void> _openAddReviewSheet() async {
    int stars = 5;
    final ctrl = TextEditingController();
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${widget.shopName} — রেটিং ও রিভিউ দিন',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final idx = i + 1;
                    return IconButton(
                      onPressed: () => setSheet(() => stars = idx),
                      icon: Icon(
                        idx <= stars
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 34,
                        color: const Color(0xFFF59E0B),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'দোকান ও পণ্য সম্পর্কে আপনার অভিজ্ঞতা লিখুন...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PartnerTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('রিভিউ সাবমিট করুন'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (submitted == true && mounted) {
      final acc = AuthService.cachedAccount;
      setState(() {
        _reviews.insert(0, {
          'name': (acc?.name.isNotEmpty == true) ? acc!.name : 'গ্রাহক',
          'rating': stars,
          'comment': ctrl.text.trim().isNotEmpty
              ? ctrl.text.trim()
              : 'চমৎকার সার্ভিস!',
          'date': 'এইমাত্র',
        });
      });
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final ratingBn = _avgRating
        .toStringAsFixed(1)
        .replaceAllMapped(
          RegExp(r'\d'),
          (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)],
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'দোকানের প্রোফাইল',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          // Shop Header Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  widget.shopName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.verified_rounded,
                                color: Color(0xFF86EFAC),
                                size: 17,
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            AppLocationStore.shortLabel,
                            style: const TextStyle(
                              color: Color(0xFFDBEAFE),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFFBBF24),
                                size: 16,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '$ratingBn (${PartnerFinanceService.toBn(_reviews.length)} রিভিউ)',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '• ${PartnerFinanceService.toBn(widget.catalogProducts.length)}টি পণ্য',
                                style: const TextStyle(
                                  color: Color(0xFFDBEAFE),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openAddReviewSheet,
                        icon: const Icon(
                          Icons.star_outline_rounded,
                          size: 17,
                          color: Colors.white,
                        ),
                        label: const Text(
                          'রেটিং ও রিভিউ দিন',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Shop Products (3-column grid)
          const Text(
            'দোকানের সব পণ্য',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.64,
            ),
            itemCount: widget.catalogProducts.length,
            itemBuilder: (_, i) {
              final prod = widget.catalogProducts[i];
              final imgPath =
                  (prod.imageAsset != null && prod.imageAsset!.isNotEmpty)
                  ? prod.imageAsset!
                  : PartnerFinanceService.defaultImageForProduct(
                      prod.name,
                      prod.category,
                    );
              return InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () async {
                  final res = await Navigator.of(context)
                      .push<Map<String, dynamic>>(
                        MaterialPageRoute(
                          builder: (_) => _PersonalProductDetailPage(
                            product: prod,
                            shopName: widget.shopName,
                            catalogProducts: widget.catalogProducts,
                          ),
                        ),
                      );
                  if (res != null && context.mounted) {
                    Navigator.of(context).pop(res);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: SizedBox(
                            width: double.infinity,
                            child: ProductImageThumb(imagePath: imgPath),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        prod.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        PartnerFinanceService.formatTaka(prod.sellPrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(prod.sellPrice * 0.02)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),

          // Customer Reviews Section
          Row(
            children: [
              const Text(
                'গ্রাহক রিভিউ ও রেটিং',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '★ $ratingBn',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFD97706),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._reviews.map((r) {
            final stars = (r['rating'] as num?)?.toInt() ?? 5;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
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
                      Text(
                        r['name'].toString(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: List.generate(
                          5,
                          (i) => Icon(
                            i < stars
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            size: 14,
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    r['comment'].toString(),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    r['date'].toString(),
                    style: TextStyle(fontSize: 10.5, color: mutedCol),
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

class _PersonalOrderConfirmPage extends StatefulWidget {
  final BusinessProduct initialProduct;
  final List<({BusinessProduct product, int qty})>? initialCart;
  final String shopName;
  final List<BusinessProduct> catalogProducts;

  const _PersonalOrderConfirmPage({
    required this.initialProduct,
    this.initialCart,
    required this.shopName,
    required this.catalogProducts,
  });

  @override
  State<_PersonalOrderConfirmPage> createState() =>
      _PersonalOrderConfirmPageState();
}

class _PersonalOrderConfirmPageState extends State<_PersonalOrderConfirmPage> {
  final List<({BusinessProduct product, int qty})> _cart = [];
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _upazilaCtrl;
  late final TextEditingController _addrCtrl;
  final TextEditingController _noteCtrl = TextEditingController();

  String _paymentMethod = 'cod'; // cod | online
  String _onlineChannel = 'বিকাশ';

  @override
  void initState() {
    super.initState();
    if (widget.initialCart != null && widget.initialCart!.isNotEmpty) {
      _cart.addAll(widget.initialCart!);
    } else {
      _cart.add((product: widget.initialProduct, qty: 1));
    }
    final acc = AuthService.cachedAccount;
    final loc = AppLocationStore.notifier.value;
    _nameCtrl = TextEditingController(text: acc?.name ?? '');
    _phoneCtrl = TextEditingController(text: acc?.phone ?? '');
    _districtCtrl = TextEditingController(
      text: loc.district == 'সব জেলা' ? '' : loc.district,
    );
    _upazilaCtrl = TextEditingController(
      text: loc.upazila == 'সব উপজেলা' ? '' : loc.upazila,
    );
    _addrCtrl = TextEditingController(
      text: (acc?.address.isNotEmpty == true) ? acc!.address : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _districtCtrl.dispose();
    _upazilaCtrl.dispose();
    _addrCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _subtotal =>
      _cart.fold<double>(0.0, (s, it) => s + (it.product.sellPrice * it.qty));

  double get _deliveryCharge => _subtotal >= 1500 ? 0.0 : 60.0;

  double get _cashbackTaka => _subtotal * 0.02;

  double get _grandTotal => _subtotal + _deliveryCharge;

  void _updateQty(int idx, int delta) {
    setState(() {
      final cur = _cart[idx];
      final next = cur.qty + delta;
      if (next <= 0) {
        if (_cart.length > 1) _cart.removeAt(idx);
      } else {
        _cart[idx] = (product: cur.product, qty: next);
      }
    });
  }

  Future<void> _openAddMoreProductSheet() async {
    final available = widget.catalogProducts;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.65,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'আরও পণ্য যুক্ত করুন',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: available.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final prod = available[i];
                    return ListTile(
                      title: Text(
                        prod.name,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${PartnerFinanceService.formatTaka(prod.sellPrice)} • ক্যাশব্যাক ${PartnerFinanceService.formatTaka(prod.sellPrice * 0.02)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            final existing = _cart.indexWhere(
                              (e) => e.product.id == prod.id,
                            );
                            if (existing >= 0) {
                              _cart[existing] = (
                                product: _cart[existing].product,
                                qty: _cart[existing].qty + 1,
                              );
                            } else {
                              _cart.add((product: prod, qty: 1));
                            }
                          });
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: PartnerTheme.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          minimumSize: const Size(0, 34),
                        ),
                        child: const Text('যুক্ত করুন', style: TextStyle(fontSize: 12)),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmOrder() {
    final phoneDigits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (_nameCtrl.text.trim().isEmpty || phoneDigits.length != 11) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('অনুগ্রহ করে নাম ও ১১ সংখ্যার মোবাইল নম্বর দিন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    final fullAddress = [
      _addrCtrl.text.trim(),
      _upazilaCtrl.text.trim(),
      _districtCtrl.text.trim(),
    ].where((s) => s.isNotEmpty).join(', ');
    if (fullAddress.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('অনুগ্রহ করে ডেলিভারি ঠিকানা (জেলা, উপজেলা ও বাড়ি/এলাকা) লিখুন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    final summary = _cart.length == 1
        ? '${_cart.first.product.name} × ${PartnerFinanceService.toBn(_cart.first.qty)}'
        : '${_cart.first.product.name} ও আরও ${PartnerFinanceService.toBn(_cart.length - 1)}টি পণ্য';
    final payLabel = _paymentMethod == 'cod'
        ? 'ক্যাশ অন ডেলিভারি'
        : 'অনলাইন পেমেন্ট ($_onlineChannel)';
    _PersonalCartStore.clear();
    Navigator.of(context).pop(<String, dynamic>{
      'subtotal': _subtotal,
      'deliveryCharge': _deliveryCharge,
      'total': _grandTotal,
      'cashback': _cashbackTaka,
      'productSummary': summary,
      'paymentMethod': payLabel,
      'customerName': _nameCtrl.text.trim(),
      'phone': phoneDigits,
      'address': fullAddress,
      'note': _noteCtrl.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final inputFill = isDark
        ? const Color(0xFF151E32)
        : const Color(0xFFF8FAFC);
    final totalQty = _cart.fold<int>(0, (s, e) => s + e.qty);
    final remainingForFreeDelivery = (1500.0 - _subtotal).clamp(0.0, 1500.0);

    InputDecoration fieldDec(String label, IconData icon, {String? hint}) {
      return InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 19, color: PartnerTheme.primaryBlue),
        isDense: true,
        filled: true,
        fillColor: inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: borderCol),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: borderCol),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: PartnerTheme.primaryBlue,
            width: 1.4,
          ),
        ),
      );
    }

    Widget sectionHeader(IconData icon, String title, {Widget? trailing}) {
      return Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: PartnerTheme.primaryBlue),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?trailing,
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'অর্ডার কনফার্ম করুন',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          // 0. Hero Gradient Checkout Header + Free Delivery Progress
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: PartnerTheme.primaryBlue.withValues(alpha: 0.2),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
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
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.shopName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'মোট ${PartnerFinanceService.toBn(totalQty)}টি পণ্য • ক্যাশব্যাক ${PartnerFinanceService.formatTaka(_cashbackTaka)}',
                            style: const TextStyle(
                              color: Color(0xFFDBEAFE),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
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
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 13,
                            color: Colors.white,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'নিরাপদ অর্ডার',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        remainingForFreeDelivery <= 0
                            ? Icons.celebration_rounded
                            : Icons.local_shipping_outlined,
                        color: const Color(0xFF86EFAC),
                        size: 16,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          remainingForFreeDelivery <= 0
                              ? 'অভিনন্দন! এই অর্ডারে ডেলিভারি চার্জ সম্পূর্ণ ফ্রি!'
                              : 'আরও ${PartnerFinanceService.formatTaka(remainingForFreeDelivery)} টাকার পণ্য নিলেই ফ্রি ডেলিভারি!',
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
          const SizedBox(height: 12),

          // 1. Cart Products Card with Thumbnails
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
                sectionHeader(
                  Icons.shopping_cart_outlined,
                  'আপনার কার্ট (${PartnerFinanceService.toBn(_cart.length)}টি পণ্য)',
                  trailing: InkWell(
                    onTap: _openAddMoreProductSheet,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 15,
                            color: PartnerTheme.primaryBlue,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'আরও পণ্য',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ...List.generate(_cart.length, (idx) {
                  final item = _cart[idx];
                  final p = item.product;
                  final lineTotal = p.sellPrice * item.qty;
                  final thumbPath =
                      (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                      ? p.imageAsset!
                      : PartnerFinanceService.defaultImageForProduct(
                          p.name,
                          p.category,
                        );
                  return Container(
                    margin: EdgeInsets.only(
                      bottom: idx == _cart.length - 1 ? 0 : 9,
                    ),
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: inputFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 54,
                            height: 54,
                            child: ProductImageThumb(imagePath: thumbPath),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                PartnerFinanceService.formatTaka(lineTotal),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: PartnerTheme.primaryBlue,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(lineTotal * 0.02)}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: PartnerTheme.primaryEmerald,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderCol),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () => _updateQty(idx, -1),
                                borderRadius: BorderRadius.circular(9),
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(Icons.remove_rounded, size: 17),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                ),
                                child: Text(
                                  PartnerFinanceService.toBn(item.qty),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => _updateQty(idx, 1),
                                borderRadius: BorderRadius.circular(9),
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 17,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Delivery Details Card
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
                sectionHeader(Icons.location_on_outlined, 'ডেলিভারি তথ্য'),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: fieldDec(
                    'গ্রাহকের নাম *',
                    Icons.person_outline_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  decoration: fieldDec(
                    'মোবাইল নম্বর (১১ সংখ্যা) *',
                    Icons.phone_outlined,
                    hint: '01XXXXXXXXX',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _districtCtrl,
                        decoration: fieldDec(
                          'জেলা *',
                          Icons.map_outlined,
                          hint: 'যেমন: ঢাকা',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _upazilaCtrl,
                        decoration: fieldDec(
                          'উপজেলা / থানা *',
                          Icons.location_city_outlined,
                          hint: 'যেমন: মিরপুর',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _addrCtrl,
                  maxLines: 2,
                  decoration: fieldDec(
                    'বাড়ি / রোড / গ্রাম / এলাকা *',
                    Icons.home_outlined,
                    hint: 'বাড়ি নং, রোড নং, বাজার বা মহল্লা',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noteCtrl,
                  decoration: fieldDec(
                    'অতিরিক্ত নোট (ঐচ্ছিক)',
                    Icons.edit_note_rounded,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Payment Method Card (Cash on Delivery vs Online Payment)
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
                sectionHeader(
                  Icons.account_balance_wallet_outlined,
                  'পেমেন্ট পদ্ধতি',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _paymentMethod = 'cod'),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: _paymentMethod == 'cod'
                                ? PartnerTheme.primaryBlue.withValues(
                                    alpha: 0.09,
                                  )
                                : inputFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _paymentMethod == 'cod'
                                  ? PartnerTheme.primaryBlue
                                  : borderCol,
                              width: _paymentMethod == 'cod' ? 1.6 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _paymentMethod == 'cod'
                                    ? Icons.check_circle_rounded
                                    : Icons.local_shipping_outlined,
                                size: 22,
                                color: PartnerTheme.primaryBlue,
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'ক্যাশ অন ডেলিভারি',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'পণ্য হাতে পেয়ে টাকা দিন',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: mutedCol,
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
                        onTap: () => setState(() => _paymentMethod = 'online'),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: _paymentMethod == 'online'
                                ? PartnerTheme.primaryBlue.withValues(
                                    alpha: 0.09,
                                  )
                                : inputFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _paymentMethod == 'online'
                                  ? PartnerTheme.primaryBlue
                                  : borderCol,
                              width: _paymentMethod == 'online' ? 1.6 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _paymentMethod == 'online'
                                    ? Icons.check_circle_rounded
                                    : Icons.payment_rounded,
                                size: 22,
                                color: PartnerTheme.primaryBlue,
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'অনলাইন পেমেন্ট',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'বিকাশ, নগদ, রকেট, কার্ড',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: mutedCol,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_paymentMethod == 'online') ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final ch in const [
                        ('বিকাশ', Color(0xFFE2136E)),
                        ('নগদ', Color(0xFFF7941D)),
                        ('রকেট', Color(0xFF8C3494)),
                        ('ব্যাংক কার্ড', Color(0xFF1D4ED8)),
                      ])
                        ChoiceChip(
                          label: Text(ch.$1),
                          selected: _onlineChannel == ch.$1,
                          selectedColor: ch.$2,
                          side: BorderSide(
                            color: _onlineChannel == ch.$1 ? ch.$2 : borderCol,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _onlineChannel == ch.$1
                                ? Colors.white
                                : null,
                          ),
                          onSelected: (_) =>
                              setState(() => _onlineChannel = ch.$1),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4. Order Summary Card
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
                sectionHeader(Icons.receipt_long_outlined, 'বিলের হিসাব'),
                const SizedBox(height: 10),
                _sumRow(
                  'পণ্যের ক্রয়মূল্য (সাবটোটাল)',
                  PartnerFinanceService.formatTaka(_subtotal),
                  mutedCol,
                ),
                _sumRow(
                  'ডেলিভারি চার্জ',
                  _deliveryCharge == 0
                      ? 'ফ্রি'
                      : PartnerFinanceService.formatTaka(_deliveryCharge),
                  _deliveryCharge == 0
                      ? PartnerTheme.primaryEmerald
                      : mutedCol,
                  bold: _deliveryCharge == 0,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryEmerald.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.card_giftcard_rounded,
                        size: 17,
                        color: PartnerTheme.primaryEmerald,
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'ওয়ালেট ক্যাশব্যাক পাবেন',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.primaryEmerald,
                          ),
                        ),
                      ),
                      Text(
                        PartnerFinanceService.formatTaka(_cashbackTaka),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 18),
                Row(
                  children: [
                    const Text(
                      'সর্বমোট পরিশোধযোগ্য',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      PartnerFinanceService.formatTaka(_grandTotal),
                      style: const TextStyle(
                        fontSize: 18.5,
                        fontWeight: FontWeight.w800,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: borderCol)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'সর্বমোট',
                    style: TextStyle(fontSize: 11, color: mutedCol),
                  ),
                  Text(
                    PartnerFinanceService.formatTaka(_grandTotal),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PartnerTheme.primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _confirmOrder,
                    icon: const Icon(Icons.check_circle_rounded, size: 19),
                    label: const Text(
                      'অর্ডার কনফার্ম করুন',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sumRow(String label, String val, Color col, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: col,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            val,
            style: TextStyle(
              fontSize: 13,
              color: col,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class PersonalTourTravelsScreen extends StatefulWidget {
  final int initialTab;
  const PersonalTourTravelsScreen({super.key, this.initialTab = 0});

  @override
  State<PersonalTourTravelsScreen> createState() =>
      _PersonalTourTravelsScreenState();
}

class _PersonalTourTravelsScreenState extends State<PersonalTourTravelsScreen> {
  static const String _bookingsPrefKey = 'priyodeal_tour_bookings_v1';

  late int _activeTab;
  String _searchQuery = '';
  final TextEditingController _fromCtrl = TextEditingController();
  final TextEditingController _toCtrl = TextEditingController();

  String _bookingDateFilter = 'all'; // all | day | month | year | custom
  DateTimeRange? _bookingCustomRange;
  bool _showBookingSearch = false;
  String _bookingSearchQuery = '';
  final TextEditingController _bookingSearchCtrl = TextEditingController();

  List<Map<String, dynamic>> _bookings = [];

  static const List<Map<String, dynamic>> _packages = [
    {
      'id': 'TRV-001',
      'title': 'কক্সবাজার ৩ দিন ২ রাত প্যাকেজ',
      'agency': 'প্রিয়ডিল হলিডেজ',
      'category': 'ট্যুর প্যাকেজ',
      'location': 'চট্টগ্রাম • কক্সবাজার',
      'duration': '৩ দিন ২ রাত',
      'price': 6500.0,
      'includes': 'এসি বাস + ৩ স্টার হোটেল + সকালের নাশতা ও গাইড',
    },
    {
      'id': 'TRV-002',
      'title': 'সাজেক ভ্যালি ও খাগড়াছড়ি গ্রুপ ট্যুর',
      'agency': 'গ্রিন হিলস ট্রাভেলস',
      'category': 'ট্যুর প্যাকেজ',
      'location': 'চট্টগ্রাম • রাঙ্গামাটি',
      'duration': '২ দিন ১ রাত',
      'price': 5200.0,
      'includes': 'চাঁদের গাড়ি + কটেজ + ৬ বেলা খাবার ও সাইটসিইং',
    },
    {
      'id': 'TRV-003',
      'title': 'সিলেট ও শ্রীমঙ্গল ট্যুর প্যাকেজ',
      'agency': 'প্রিয়ডিল হলিডেজ',
      'category': 'ট্যুর প্যাকেজ',
      'location': 'সিলেট • মৌলভীবাজার',
      'duration': '২ দিন ১ রাত',
      'price': 4800.0,
      'includes': 'চা বাগান, জাফলং, রাতারগুল ও রিসোর্ট স্টে',
    },
    {
      'id': 'TRV-004',
      'title': 'সেন্টমার্টিন দ্বীপ ২ দিন ১ রাত ট্যুর',
      'agency': 'সি-ভিউ ট্রাভেলস',
      'category': 'ট্যুর প্যাকেজ',
      'location': 'চট্টগ্রাম • কক্সবাজার',
      'duration': '২ দিন ১ রাত',
      'price': 7200.0,
      'includes': 'এসি বাস + জাহাজ টিকিট + বিচ রিসোর্ট ও বারবিকিউ',
    },
    {
      'id': 'TRV-005',
      'title': 'সুন্দরবন ক্রুজ ৩ দিন ২ রাত ট্যুর',
      'agency': 'বেঙ্গল অ্যাডভেঞ্চার',
      'category': 'ট্যুর প্যাকেজ',
      'location': 'খুলনা • বাগেরহাট',
      'duration': '৩ দিন ২ রাত',
      'price': 9500.0,
      'includes': 'ক্রুজ শিপ + কটকা ও করমজল ভ্রমণ + সকল খাবার',
    },
  ];

  static List<String> get _allBangladeshLocations {
    final set = <String>{
      'ঢাকা', 'গাজীপুর', 'নারায়ণগঞ্জ', 'নরসিংদী', 'মুন্সীগঞ্জ', 'মানিকগঞ্জ',
      'টাঙ্গাইল', 'কিশোরগঞ্জ', 'ফরিদপুর', 'মাদারীপুর', 'শরীয়তপুর', 'গোপালগঞ্জ', 'রাজবাড়ী',
      'চট্টগ্রাম', 'কক্সবাজার', 'রাঙ্গামাটি', 'বান্দরবান', 'খাগড়াছড়ি', 'কুমিল্লা',
      'ব্রাহ্মণবাড়িয়া', 'চাঁদপুর', 'ফেনী', 'নোয়াখালী', 'লক্ষ্মীপুর',
      'সিলেট', 'মৌলভীবাজার', 'হবিগঞ্জ', 'সুনামগঞ্জ',
      'রাজশাহী', 'বগুড়া', 'পাবনা', 'সিরাজগঞ্জ', 'নাটোর', 'নওগাঁ', 'জয়পুরহাট', 'চাঁপাইনবাবগঞ্জ',
      'খুলনা', 'যশোর', 'সাতক্ষীরা', 'বাগেরহাট', 'কুষ্টিয়া', 'ঝিনাইদহ', 'চুয়াডাঙ্গা', 'মেহেরপুর', 'মাগুরা', 'নড়াইল',
      'বরিশাল', 'পটুয়াখালী', 'ভোলা', 'পিরোজপুর', 'ঝালকাঠি', 'বরগুনা',
      'রংপুর', 'দিনাজপুর', 'কুড়িগ্রাম', 'গাইবান্ধা', 'নীলফামারী', 'লালমনিরহাট', 'ঠাকুরগাঁও', 'পঞ্চগড়',
      'ময়মনসিংহ', 'জামালপুর', 'শেরপুর', 'নেত্রকোনা',
      'সাজেক ভ্যালি', 'সেন্টমার্টিন', 'শ্রীমঙ্গল', 'জাফলং', 'সুন্দরবন', 'কুয়াকাটা', 'টাঙ্গুয়ার হাওর',
    };
    for (final divEntry in AppLocationStore.bdLocations.entries) {
      if (divEntry.key == 'সব বিভাগ') continue;
      for (final distEntry in divEntry.value.entries) {
        if (distEntry.key == 'সব জেলা') continue;
        set.add(distEntry.key);
        for (final up in distEntry.value) {
          if (up != 'সব উপজেলা') set.add('$up, ${distEntry.key}');
        }
      }
    }
    return set.toList();
  }

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    AppLocationStore.load().then((_) {
      if (mounted && _fromCtrl.text.trim().isEmpty) {
        _fromCtrl.text = AppLocationStore.isNationwide
            ? 'ঢাকা'
            : AppLocationStore.shortLabel;
      }
    });
    _loadBookings();
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _bookingSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_bookingsPrefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _bookings = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _saveBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_bookingsPrefKey, jsonEncode(_bookings));
    } catch (_) {}
  }

  bool _matchesBookingDate(Map<String, dynamic> b) {
    if (_bookingDateFilter == 'all') return true;
    final raw = (b['rawDateIso'] ?? '').toString();
    final dt = DateTime.tryParse(raw);
    if (dt == null) return true;
    final now = DateTime.now();
    if (_bookingDateFilter == 'day') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }
    if (_bookingDateFilter == 'month') {
      return dt.year == now.year && dt.month == now.month;
    }
    if (_bookingDateFilter == 'year') {
      return dt.year == now.year;
    }
    if (_bookingDateFilter == 'custom' && _bookingCustomRange != null) {
      final start = DateTime(
        _bookingCustomRange!.start.year,
        _bookingCustomRange!.start.month,
        _bookingCustomRange!.start.day,
      );
      final end = DateTime(
        _bookingCustomRange!.end.year,
        _bookingCustomRange!.end.month,
        _bookingCustomRange!.end.day,
        23,
        59,
        59,
      );
      return !dt.isBefore(start) && !dt.isAfter(end);
    }
    return true;
  }

  bool _matchesBookingSearch(Map<String, dynamic> b) {
    final q = _bookingSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay =
        '${b['title'] ?? ''} ${b['agency'] ?? ''} ${b['txId'] ?? ''} ${b['id'] ?? ''} ${b['location'] ?? ''}'
            .toLowerCase();
    return hay.contains(q);
  }

  Future<void> _pickBookingCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          _bookingCustomRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
      helpText: 'তারিখ নির্বাচন করুন',
      saveText: 'প্রয়োগ করুন',
    );
    if (picked != null && mounted) {
      setState(() {
        _bookingCustomRange = picked;
        _bookingDateFilter = 'custom';
      });
    }
  }

  Future<void> _openTourLocationPicker({
    required String title,
    required List<String> suggestions,
    required TextEditingController targetCtrl,
    bool updateFilter = false,
  }) async {
    String q = targetCtrl.text.trim();
    final searchCtrl = TextEditingController(text: q);
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final filtered = q.isEmpty
              ? suggestions
              : suggestions
                    .where((s) => s.toLowerCase().contains(q.toLowerCase()))
                    .toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.7,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            color: Color(0xFF7C3AED),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: TextField(
                        controller: searchCtrl,
                        autofocus: true,
                        onChanged: (v) => setSheet(() => q = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'এলাকা বা ঠিকানা লিখুন বা নিচ থেকে বাছুন...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 19,
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xFFF1F5F9),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    if (q.isNotEmpty)
                      ListTile(
                        leading: const Icon(
                          Icons.add_location_alt_outlined,
                          color: Color(0xFF7C3AED),
                        ),
                        title: Text(
                          'ম্যানুয়াল ঠিকানা ব্যবহার করুন: "$q"',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF7C3AED),
                          ),
                        ),
                        onTap: () => Navigator.pop(ctx, q),
                      ),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final item = filtered[i];
                          return ListTile(
                            leading: const Icon(
                              Icons.place_outlined,
                              size: 19,
                              color: Color(0xFF64748B),
                            ),
                            title: Text(
                              item,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onTap: () => Navigator.pop(ctx, item),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
    if (picked != null && mounted) {
      setState(() {
        targetCtrl.text = picked;
        if (updateFilter) {
          _searchQuery = picked == 'সব গন্তব্য' ? '' : picked;
        }
      });
    }
  }

  Future<void> _openPackageDetail(Map<String, dynamic> pkg) async {
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _TourPackageDetailPage(
          pkg: pkg,
          allPackages: _packages,
        ),
      ),
    );
    if (res == null || !mounted) return;
    await _saveTourBookingResult(pkg, res);
  }

  Future<void> _saveTourBookingResult(
    Map<String, dynamic> pkg,
    Map<String, dynamic> res,
  ) async {
    final now = DateTime.now();
    final ts = now.millisecondsSinceEpoch;
    final bookingId = 'TRV-${ts.toString().substring(7)}';
    final txId = 'TXN-TRV-${(ts % 1000000).toString().padLeft(6, '0')}';
    final persons = (res['persons'] as num?)?.toInt() ?? 1;
    final unitPrice = (pkg['price'] as num).toDouble();
    final total = (res['total'] as num?)?.toDouble() ?? (unitPrice * persons);
    final cashback = total * 0.02;
    final travelDateStr = (res['travelDate'] ?? '').toString();
    final bookedDateStr = PartnerFinanceService.formatBnDate(now);
    final phoneDigits = (res['phone'] ?? '').toString();
    final travelerName = (res['name'] ?? '').toString();
    final payMethod = (res['paymentMethod'] ?? 'অনলাইন পেমেন্ট (বিকাশ)')
        .toString();
    final seats = (res['seats'] ?? '').toString();
    final packageType = (res['packageType'] ?? 'সিঙ্গেল').toString();
    final seatList = seats
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (seatList.isNotEmpty) {
      await _TourSeatStore.bookSeats(
        (pkg['id'] ?? pkg['title']).toString(),
        seatList,
      );
    }

    setState(() {
      _bookings.insert(0, {
        'id': bookingId,
        'txId': txId,
        'title': pkg['title'],
        'agency': pkg['agency'],
        'location': pkg['location'],
        'packageType': packageType,
        'persons': persons,
        'seats': seats,
        'travelDate': travelDateStr,
        'date': bookedDateStr,
        'rawDateIso': now.toIso8601String(),
        'amount': total,
        'cashback': cashback,
        'paymentMethod': payMethod,
        'customerName': travelerName,
        'phone': phoneDigits,
        'status': 'বুকিং কনফার্মড',
      });
      _activeTab = 1;
    });
    await _saveBookings();
    await PersonalWalletStore.addCashback(
      shopName: pkg['agency'].toString(),
      productName: pkg['title'].toString(),
      purchaseAmount: total,
    );
    if (!mounted) return;
    // Congratulations celebration popup before showing the voucher
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: PartnerTheme.primaryEmerald.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.celebration_rounded,
                size: 36,
                color: PartnerTheme.primaryEmerald,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'অভিনন্দন!',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: PartnerTheme.primaryEmerald,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'আপনার "${pkg['title']}" বুকিং সফলভাবে সম্পন্ন হয়েছে! শুভ ভ্রমণ ও আনন্দময় যাত্রার শুভেচ্ছা রইলো।',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: PartnerTheme.primaryEmerald.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'ওয়ালেটে ${PartnerFinanceService.formatTaka(cashback)} ক্যাশব্যাক যুক্ত হয়েছে',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: PartnerTheme.primaryEmerald,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.receipt_long_rounded, size: 18),
                label: const Text(
                  'ভাউচার দেখুন',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    await _showTransactionVoucherDialog(
      context,
      title: 'ট্যুর ও ট্রাভেলস ভাউচার',
      txId: txId,
      amount: total,
      rows: [
        ('বুকিং আইডি', bookingId),
        ('প্যাকেজ', pkg['title'].toString()),
        ('প্যাকেজের ধরন', packageType),
        ('এজেন্সি', pkg['agency'].toString()),
        if (seats.isNotEmpty) ('সিট নম্বর', seats),
        ('যাত্রীর নাম', travelerName),
        ('মোবাইল', phoneDigits),
        ('যাত্রীর সংখ্যা', '${PartnerFinanceService.toBn(persons)} জন'),
        ('ভ্রমণের তারিখ', travelDateStr),
        ('পেমেন্ট পদ্ধতি', payMethod),
        ('ওয়ালেট ক্যাশব্যাক', PartnerFinanceService.formatTaka(cashback)),
        ('স্ট্যাটাস', 'বুকিং কনফার্মড'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final q = _searchQuery.trim().toLowerCase();
    final filteredPackages = _packages.where((pkg) {
      if (!AppLocationStore.isNationwide) {
        final locText = '${pkg['location']} ${pkg['title']}';
        if (!AppLocationStore.matchesLocation(locText) &&
            !locText.contains('সারা দেশ')) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hay =
            '${pkg['title']} ${pkg['agency']} ${pkg['location']} ${pkg['category']}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    final filteredBookings = _bookings
        .where((b) => _matchesBookingDate(b) && _matchesBookingSearch(b))
        .toList();
    final totalTourSpend = filteredBookings.fold<double>(
      0.0,
      (s, b) => s + ((b['amount'] as num?)?.toDouble() ?? 0.0),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ট্যুর অ্যান্ড ট্রাভেলস',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          AppLocationStore.compactButton(context),
          const SizedBox(width: 6),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: AppLocationStore.notifier,
        builder: (_, _, _) => Column(
          children: [
            // Top 2-Tab Switcher
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF151E32)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                ),
                child: Row(
                  children: [
                    for (final tab in const [
                      (0, 'প্যাকেজ ও সেবা'),
                      (1, 'আমার বুকিং ও ট্র্যাকিং'),
                    ])
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _activeTab = tab.$1),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _activeTab == tab.$1
                                  ? const Color(0xFF7C3AED)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              tab.$2,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _activeTab == tab.$1
                                    ? Colors.white
                                    : mutedCol,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _activeTab == 0
                  ? Column(
                      children: [
                        // Destination & Packages Dashboard Banner
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF5B21B6), Color(0xFF7C3AED)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.explore_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    const Expanded(
                                      child: Text(
                                        'লোকেশন',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981)
                                            .withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFF86EFAC)
                                              .withValues(alpha: 0.6),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF86EFAC),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'রানিং ট্যুর: ${PartnerFinanceService.toBn(filteredPackages.length)}টি',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // Manual Route Builder: কোথা থেকে -> কোথায় যাবেন (Tap to pick or type manually)
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _fromCtrl,
                                        readOnly: true,
                                        onTap: () => _openTourLocationPicker(
                                          title: 'কোথা থেকে যাত্রা করবেন?',
                                          targetCtrl: _fromCtrl,
                                          suggestions: _allBangladeshLocations,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'কোথা থেকে',
                                          hintStyle: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.white.withValues(
                                              alpha: 0.75,
                                            ),
                                          ),
                                          prefixIcon: const Icon(
                                            Icons.my_location_rounded,
                                            size: 15,
                                            color: Colors.white,
                                          ),
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 8,
                                              ),
                                          filled: true,
                                          fillColor: Colors.white.withValues(
                                            alpha: 0.14,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 5,
                                      ),
                                      child: Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: _toCtrl,
                                        readOnly: true,
                                        onTap: () => _openTourLocationPicker(
                                          title: 'গন্তব্য (কোথায় যাবেন?)',
                                          targetCtrl: _toCtrl,
                                          updateFilter: false,
                                          suggestions: [
                                            'সব গন্তব্য',
                                            ..._allBangladeshLocations,
                                          ],
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'কোথায় যাবেন?',
                                          hintStyle: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.white.withValues(
                                              alpha: 0.75,
                                            ),
                                          ),
                                          prefixIcon: const Icon(
                                            Icons.location_on_outlined,
                                            size: 15,
                                            color: Colors.white,
                                          ),
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 8,
                                              ),
                                          filled: true,
                                          fillColor: Colors.white.withValues(
                                            alpha: 0.14,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      final dest = _toCtrl.text.trim();
                                      setState(() {
                                        _searchQuery =
                                            (dest.isEmpty ||
                                                dest == 'সব গন্তব্য')
                                            ? ''
                                            : dest;
                                      });
                                    },
                                    icon: const Icon(
                                      Icons.search_rounded,
                                      size: 17,
                                    ),
                                    label: const Text(
                                      'ট্যুর সার্চ করুন',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF5B21B6),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 9,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: filteredPackages.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.flight_takeoff_rounded,
                                        size: 44,
                                        color: mutedCol,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'এই এলাকায় কোনো প্যাকেজ পাওয়া যায়নি',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: mutedCol,
                                        ),
                                      ),
                                      if (!AppLocationStore.isNationwide) ...[
                                        const SizedBox(height: 10),
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              AppLocationStore.save(
                                                'সব বিভাগ',
                                                'সব জেলা',
                                                'সব উপজেলা',
                                              ),
                                          icon: const Icon(
                                            Icons.public_rounded,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'সারা দেশের প্যাকেজ দেখুন',
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                )
                              : GridView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    4,
                                    14,
                                    24,
                                  ),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 10,
                                        mainAxisSpacing: 10,
                                        childAspectRatio: 0.67,
                                      ),
                                  itemCount: filteredPackages.length,
                                  itemBuilder: (_, i) {
                                    final pkg = filteredPackages[i];
                                    final price = (pkg['price'] as num)
                                        .toDouble();
                                    final t = pkg['title'].toString();
                                    final (
                                      Color c1,
                                      Color c2,
                                      IconData ic,
                                    ) = t.contains('কক্সবাজার')
                                        ? (
                                            const Color(0xFF0284C7),
                                            const Color(0xFF0EA5E9),
                                            Icons.beach_access_rounded,
                                          )
                                        : t.contains('সাজেক')
                                        ? (
                                            const Color(0xFF047857),
                                            const Color(0xFF10B981),
                                            Icons.landscape_rounded,
                                          )
                                        : t.contains('সিলেট')
                                        ? (
                                            const Color(0xFF15803D),
                                            const Color(0xFF22C55E),
                                            Icons.park_rounded,
                                          )
                                        : t.contains('মাইক্রোবাস')
                                        ? (
                                            const Color(0xFF1D4ED8),
                                            const Color(0xFF3B82F6),
                                            Icons.directions_car_rounded,
                                          )
                                        : (
                                            const Color(0xFF5B21B6),
                                            const Color(0xFF7C3AED),
                                            Icons.flight_takeoff_rounded,
                                          );
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(15),
                                      onTap: () => _openPackageDetail(pkg),
                                      child: Container(
                                        padding: const EdgeInsets.all(9),
                                        decoration: BoxDecoration(
                                          color: cardBg,
                                          borderRadius:
                                              BorderRadius.circular(15),
                                          border: Border.all(color: borderCol),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Container(
                                                width: double.infinity,
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    colors: [c1, c2],
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                ),
                                                child: Stack(
                                                  children: [
                                                    Center(
                                                      child: Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          Icon(
                                                            ic,
                                                            size: 32,
                                                            color: Colors.white,
                                                          ),
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                          Text(
                                                            pkg['duration']
                                                                .toString(),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize: 9.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    Positioned(
                                                      top: 5,
                                                      left: 5,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 5,
                                                              vertical: 2,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: Colors.black
                                                              .withValues(
                                                                alpha: 0.45,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                6,
                                                              ),
                                                        ),
                                                        child: const Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons.star_rounded,
                                                              size: 11,
                                                              color: Color(
                                                                0xFFFBBF24,
                                                              ),
                                                            ),
                                                            SizedBox(width: 2),
                                                            Text(
                                                              '৪.৮',
                                                              style: TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontSize: 9.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    Positioned(
                                                      bottom: 5,
                                                      right: 5,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 5,
                                                              vertical: 2,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: Colors.white
                                                              .withValues(
                                                                alpha: 0.22,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                6,
                                                              ),
                                                        ),
                                                        child: const Text(
                                                          'সিট প্ল্যান',
                                                          style: TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 8.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 7),
                                            Text(
                                              pkg['title'].toString(),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                height: 1.2,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              pkg['agency'].toString(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: mutedCol,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              PartnerFinanceService.formatTaka(
                                                price,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: PartnerTheme.primaryBlue,
                                              ),
                                            ),
                                            Text(
                                              'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(price * 0.02)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    PartnerTheme.primaryEmerald,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                      children: [
                        // Date filter + Search icon
                        Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final f in const [
                                      ('all', 'সব'),
                                      ('day', 'দিন'),
                                      ('month', 'মাস'),
                                      ('year', 'বছর'),
                                      ('custom', 'কাস্টম'),
                                    ])
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(
                                            f.$2,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: _bookingDateFilter == f.$1
                                                  ? Colors.white
                                                  : null,
                                            ),
                                          ),
                                          selected: _bookingDateFilter == f.$1,
                                          selectedColor: const Color(
                                            0xFF7C3AED,
                                          ),
                                          onSelected: (_) {
                                            if (f.$1 == 'custom') {
                                              _pickBookingCustomRange();
                                            } else {
                                              setState(
                                                () =>
                                                    _bookingDateFilter = f.$1,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'খুঁজুন',
                              onPressed: () => setState(
                                () => _showBookingSearch = !_showBookingSearch,
                              ),
                              icon: Icon(
                                _showBookingSearch
                                    ? Icons.search_off_rounded
                                    : Icons.search_rounded,
                                color: const Color(0xFF7C3AED),
                              ),
                            ),
                          ],
                        ),
                        if (_showBookingSearch) ...[
                          const SizedBox(height: 6),
                          TextField(
                            controller: _bookingSearchCtrl,
                            onChanged: (v) =>
                                setState(() => _bookingSearchQuery = v),
                            decoration: InputDecoration(
                              hintText: 'বুকিং বা ট্রানজেকশন আইডি খুঁজুন...',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 19,
                              ),
                              isDense: true,
                              filled: true,
                              fillColor: cardBg,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        // Total Tour Spend Card
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF5B21B6), Color(0xFF7C3AED)],
                            ),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.flight_takeoff_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'মোট ট্যুর ও ট্রাভেলস',
                                      style: TextStyle(
                                        color: Color(0xFFEDE9FE),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      PartnerFinanceService.formatTaka(
                                        totalTourSpend,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${PartnerFinanceService.toBn(filteredBookings.length)}টি বুকিং',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (filteredBookings.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: Text(
                                'এখনো কোনো ট্যুর বা টিকিট বুকিং নেই',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: mutedCol,
                                ),
                              ),
                            ),
                          )
                        else
                          ...filteredBookings.map((b) {
                            final txId = (b['txId'] ?? b['id'] ?? '')
                                .toString();
                            final amt =
                                (b['amount'] as num?)?.toDouble() ?? 0.0;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: borderCol),
                              ),
                              child: InkWell(
                                onTap: () => _showTransactionVoucherDialog(
                                  context,
                                  title: 'ট্যুর ও ট্রাভেলস ভাউচার',
                                  txId: txId,
                                  amount: amt,
                                  rows: [
                                    ('বুকিং আইডি', (b['id'] ?? '').toString()),
                                    ('প্যাকেজ', (b['title'] ?? '').toString()),
                                    if ((b['packageType'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      (
                                        'প্যাকেজের ধরন',
                                        (b['packageType'] ?? '').toString(),
                                      ),
                                    ('এজেন্সি', (b['agency'] ?? '').toString()),
                                    if ((b['seats'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      ('সিট নম্বর', (b['seats'] ?? '').toString()),
                                    if ((b['customerName'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      (
                                        'যাত্রীর নাম',
                                        (b['customerName'] ?? '').toString(),
                                      ),
                                    if ((b['phone'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      ('মোবাইল', (b['phone'] ?? '').toString()),
                                    if (b['persons'] != null)
                                      (
                                        'যাত্রীর সংখ্যা',
                                        '${PartnerFinanceService.toBn((b['persons'] as num).toInt())} জন',
                                      ),
                                    (
                                      'ভ্রমণের তারিখ',
                                      (b['travelDate'] ?? '').toString(),
                                    ),
                                    (
                                      'পেমেন্ট পদ্ধতি',
                                      (b['paymentMethod'] ?? '').toString(),
                                    ),
                                    if (b['cashback'] != null)
                                      (
                                        'ওয়ালেট ক্যাশব্যাক',
                                        PartnerFinanceService.formatTaka(
                                          (b['cashback'] as num).toDouble(),
                                        ),
                                      ),
                                    ('তারিখ', (b['date'] ?? '').toString()),
                                    (
                                      'স্ট্যাটাস',
                                      (b['status'] ?? 'বুকিং কনফার্মড')
                                          .toString(),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          txId,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF7C3AED),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          PartnerFinanceService.formatTaka(amt),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: PartnerTheme.primaryBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      (b['title'] ?? '').toString(),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${b['agency']} • ভ্রমণ: ${b['travelDate']}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: mutedCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HouseRentDetailPage extends StatefulWidget {
  final Map<String, dynamic> listing;
  const _HouseRentDetailPage({required this.listing});

  @override
  State<_HouseRentDetailPage> createState() => _HouseRentDetailPageState();
}

class _HouseRentDetailPageState extends State<_HouseRentDetailPage> {
  final PageController _pageCtrl = PageController();
  int _photoIdx = 0;

  static const List<({String title, String subtitle, IconData icon, Color c1, Color c2})>
      _galleryPhotos = [
    (
      title: 'ড্রয়িং ও ডাইনিং রুম',
      subtitle: 'প্রশস্ত খোলামেলা লিভিং স্পেস ও আধুনিক টাইলস',
      icon: Icons.weekend_rounded,
      c1: Color(0xFFEA580C),
      c2: Color(0xFFF97316),
    ),
    (
      title: 'মাস্টার বেডরুম',
      subtitle: 'পর্যাপ্ত আলো-বাতাস, অ্যাটাচড বাথ ও বারান্দা',
      icon: Icons.bed_rounded,
      c1: Color(0xFF0A3D7A),
      c2: Color(0xFF1D4ED8),
    ),
    (
      title: 'আধুনিক কিচেন ও বারান্দা',
      subtitle: 'লাইনের গ্যাস / সিলিন্ডার ও কেবিনেট সুবিধা',
      icon: Icons.kitchen_rounded,
      c1: Color(0xFF047857),
      c2: Color(0xFF10B981),
    ),
    (
      title: 'ভবনের বাইরের দৃশ্য ও পার্কিং',
      subtitle: '২৪ ঘণ্টা সিসিটিভি, লিফট ও নিরাপত্তা প্রহরী',
      icon: Icons.apartment_rounded,
      c1: Color(0xFF5B21B6),
      c2: Color(0xFF7C3AED),
    ),
  ];

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _openVisitRequestSheet() async {
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _HouseVisitRequestPage(listing: widget.listing),
      ),
    );
    if (res == null || !mounted) return;
    final ts = DateTime.now().millisecondsSinceEpoch;
    final txId = 'VST-RNT-${(ts % 1000000).toString().padLeft(6, '0')}';
    final rent = (widget.listing['rent'] as num).toDouble();
    await _showTransactionVoucherDialog(
      context,
      title: 'বাসা ভিজিট আবেদন কনফার্মড',
      txId: txId,
      amount: rent,
      rows: [
        ('বাসা', widget.listing['title'].toString()),
        ('এলাকা', widget.listing['location'].toString()),
        ('মাসিক ভাড়া', PartnerFinanceService.formatTaka(rent)),
        ('আবেদনকারী', (res['name'] ?? '').toString()),
        ('মোবাইল', (res['phone'] ?? '').toString()),
        ('ভিজিটের তারিখ', (res['visitDate'] ?? '').toString()),
        ('সময়', (res['timeSlot'] ?? '').toString()),
        ('মালিক', '${widget.listing['owner']} (${widget.listing['phone']})'),
        ('স্ট্যাটাস', 'ভিজিট আবেদন গৃহীত'),
      ],
    );
    if (!mounted) return;
    Navigator.of(context).pop(<String, dynamic>{
      'txId': txId,
      'title': widget.listing['title'],
      'location': widget.listing['location'],
      'rent': rent,
      'owner': '${widget.listing['owner']} (${widget.listing['phone']})',
      'visitDate': (res['visitDate'] ?? '').toString(),
      'timeSlot': (res['timeSlot'] ?? '').toString(),
      'rawDateIso': DateTime.now().toIso8601String(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.listing;
    final rent = (item['rent'] as num).toDouble();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const orange = Color(0xFFEA580C);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'বাসার ছবি ও বিস্তারিত',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 100),
        children: [
          // Swipeable Photo Gallery
          SizedBox(
            height: 210,
            child: PageView.builder(
              controller: _pageCtrl,
              itemCount: _galleryPhotos.length,
              onPageChanged: (i) => setState(() => _photoIdx = i),
              itemBuilder: (_, i) {
                final ph = _galleryPhotos[i];
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ph.c1, ph.c2],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 66,
                        height: 66,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(ph.icon, size: 36, color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        ph.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ph.subtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFF1F5F9),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_galleryPhotos.length, (i) {
              final active = i == _photoIdx;
              return Container(
                width: active ? 22 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: active ? orange : borderCol,
                  borderRadius: BorderRadius.circular(6),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          // Details Card
          Container(
            padding: const EdgeInsets.all(15),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item['type'].toString(),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: orange,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${PartnerFinanceService.formatTaka(rent)} / মাস',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: orange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  item['title'].toString(),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 16, color: mutedCol),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item['location'].toString(),
                        style: TextStyle(fontSize: 13, color: mutedCol),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Text(
                  'বিস্তারিত তথ্য: ${item['size']}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'মালিক / যোগাযোগ: ${item['owner']} (${item['phone']})',
                  style: TextStyle(fontSize: 12.5, color: mutedCol),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: borderCol)),
          ),
          child: SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _openVisitRequestSheet,
              icon: const Icon(Icons.event_available_rounded),
              label: const Text(
                'ভিজিটের জন্য আবেদন করুন',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PersonalHouseRentScreen extends StatefulWidget {
  const PersonalHouseRentScreen({super.key});

  @override
  State<PersonalHouseRentScreen> createState() =>
      _PersonalHouseRentScreenState();
}

class _PersonalHouseRentScreenState extends State<PersonalHouseRentScreen> {
  static const String _visitsPrefKey = 'priyodeal_house_visits_v1';
  int _activeTab = 0; // 0 = বাসা ভাড়া, 1 = অর্ডার ও ট্র্যাকিং
  double _minRent = 0;
  double _maxRent = 50000;
  final TextEditingController _minRentCtrl = TextEditingController(
    text: '0',
  );
  final TextEditingController _maxRentCtrl = TextEditingController(
    text: '50000',
  );
  String _selectedType = 'সব';
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  String _visitDateFilter = 'all'; // all | day | month | year | custom
  DateTimeRange? _visitCustomRange;
  bool _showVisitSearch = false;
  String _visitSearchQuery = '';
  final TextEditingController _visitSearchCtrl = TextEditingController();
  List<Map<String, dynamic>> _visits = [];

  static const List<Map<String, dynamic>> _listings = [
    {
      'id': 'RNT-001',
      'title': '৩ বেডরুম আধুনিক ফ্যামিলি ফ্ল্যাট',
      'type': 'ফ্যামিলি',
      'location': 'ঢাকা • মিরপুর ১০',
      'rent': 16500.0,
      'size': '১২৫০ বর্গফুট • ৩ বেড • ২ বাথ',
      'owner': 'মো. কামাল হোসেন',
      'phone': '01711000111',
      'booked': false,
    },
    {
      'id': 'RNT-002',
      'title': '২ বেডরুম আলো-বাতাসযুক্ত ফ্ল্যাট',
      'type': 'ফ্যামিলি',
      'location': 'ঢাকা • উত্তরা সেক্টর ৭',
      'rent': 12000.0,
      'size': '৯৫০ বর্গফুট • ২ বেড • ২ বাথ',
      'owner': 'হাজী আব্দুল মতিন',
      'phone': '01812000222',
      'booked': false,
    },
    {
      'id': 'RNT-003',
      'title': 'ব্যাচেলর সিঙ্গেল রুম (অ্যাটাচড বাথ)',
      'type': 'ব্যাচেলর',
      'location': 'ঢাকা • ধানমন্ডি ১৫',
      'rent': 6500.0,
      'size': '১ রুম • ওয়াইফাই ও লিফট সুবিধা',
      'owner': 'সাঈদুর রহমান',
      'phone': '01913000333',
      'booked': true,
    },
    {
      'id': 'RNT-004',
      'title': 'কমার্শিয়াল অফিস স্পেস (মেইন রোড)',
      'type': 'অফিস স্পেস',
      'location': 'চট্টগ্রাম • আগ্রাবাদ',
      'rent': 28000.0,
      'size': '১৫০০ বর্গফুট • জেনারেটর ও পার্কিং',
      'owner': 'সিটি প্রপার্টিজ',
      'phone': '01614000444',
      'booked': false,
    },
    {
      'id': 'RNT-005',
      'title': 'সাবলেট রুম (ছোট পরিবার / চাকরিজীবী)',
      'type': 'সাবলেট',
      'location': 'রাজশাহী • সাহেব বাজার',
      'rent': 4500.0,
      'size': '১ বেড • শেয়ার্ড কিচেন ও বারান্দা',
      'owner': 'নাসরিন আক্তার',
      'phone': '01715000555',
      'booked': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    AppLocationStore.load();
    _loadVisits();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _minRentCtrl.dispose();
    _maxRentCtrl.dispose();
    _visitSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadVisits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_visitsPrefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _visits = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _saveVisits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_visitsPrefKey, jsonEncode(_visits));
    } catch (_) {}
  }

  bool _matchesVisitDate(Map<String, dynamic> v) {
    if (_visitDateFilter == 'all') return true;
    final dt = DateTime.tryParse((v['rawDateIso'] ?? '').toString());
    if (dt == null) return true;
    final now = DateTime.now();
    if (_visitDateFilter == 'day') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }
    if (_visitDateFilter == 'month') {
      return dt.year == now.year && dt.month == now.month;
    }
    if (_visitDateFilter == 'year') return dt.year == now.year;
    if (_visitDateFilter == 'custom' && _visitCustomRange != null) {
      final start = DateTime(
        _visitCustomRange!.start.year,
        _visitCustomRange!.start.month,
        _visitCustomRange!.start.day,
      );
      final end = DateTime(
        _visitCustomRange!.end.year,
        _visitCustomRange!.end.month,
        _visitCustomRange!.end.day,
        23,
        59,
        59,
      );
      return !dt.isBefore(start) && !dt.isAfter(end);
    }
    return true;
  }

  bool _matchesVisitSearch(Map<String, dynamic> v) {
    final q = _visitSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay =
        '${v['title'] ?? ''} ${v['location'] ?? ''} ${v['txId'] ?? ''} ${v['owner'] ?? ''}'
            .toLowerCase();
    return hay.contains(q);
  }

  Future<void> _pickVisitCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          _visitCustomRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
      helpText: 'তারিখ নির্বাচন করুন',
      saveText: 'প্রয়োগ করুন',
    );
    if (picked != null && mounted) {
      setState(() {
        _visitCustomRange = picked;
        _visitDateFilter = 'custom';
      });
    }
  }

  void _setRentBounds(double minVal, double maxVal, {bool syncText = true}) {
    setState(() {
      _minRent = minVal;
      _maxRent = maxVal;
      if (syncText) {
        _minRentCtrl.text = minVal.round().toString();
        _maxRentCtrl.text = maxVal.round().toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const orange = Color(0xFFEA580C);

    final q = _searchQuery.trim().toLowerCase();
    final filtered = _listings.where((item) {
      final rent = (item['rent'] as num).toDouble();
      if (rent < _minRent || rent > _maxRent) return false;
      if (_selectedType != 'সব' && item['type'] != _selectedType) return false;
      if (!AppLocationStore.isNationwide &&
          !AppLocationStore.matchesLocation(
            '${item['location']} ${item['title']}',
          )) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${item['title']} ${item['location']} ${item['type']} ${item['size']}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'বাসা ভাড়া (To-Let)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          AppLocationStore.compactButton(context),
          const SizedBox(width: 6),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: AppLocationStore.notifier,
        builder: (_, _, _) => Column(
          children: [
            // Top 2-Tab Switcher: বাসা ভাড়া | অর্ডার ও ট্র্যাকিং
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF151E32)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                ),
                child: Row(
                  children: [
                    for (final tab in const [
                      (0, 'বাসা ভাড়া'),
                      (1, 'অর্ডার ও ট্র্যাকিং'),
                    ])
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _activeTab = tab.$1),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _activeTab == tab.$1
                                  ? orange
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              tab.$2,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _activeTab == tab.$1
                                    ? Colors.white
                                    : mutedCol,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_activeTab == 1)
              Expanded(
                child: Builder(
                  builder: (_) {
                    final filteredVisits = _visits
                        .where(
                          (v) => _matchesVisitDate(v) && _matchesVisitSearch(v),
                        )
                        .toList();
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final f in const [
                                      ('all', 'সব'),
                                      ('day', 'দিন'),
                                      ('month', 'মাস'),
                                      ('year', 'বছর'),
                                      ('custom', 'কাস্টম'),
                                    ])
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(
                                            f.$2,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: _visitDateFilter == f.$1
                                                  ? Colors.white
                                                  : null,
                                            ),
                                          ),
                                          selected: _visitDateFilter == f.$1,
                                          selectedColor: orange,
                                          onSelected: (_) {
                                            if (f.$1 == 'custom') {
                                              _pickVisitCustomRange();
                                            } else {
                                              setState(
                                                () => _visitDateFilter = f.$1,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'খুঁজুন',
                              onPressed: () => setState(
                                () => _showVisitSearch = !_showVisitSearch,
                              ),
                              icon: Icon(
                                _showVisitSearch
                                    ? Icons.search_off_rounded
                                    : Icons.search_rounded,
                                color: orange,
                              ),
                            ),
                          ],
                        ),
                        if (_showVisitSearch) ...[
                          const SizedBox(height: 6),
                          TextField(
                            controller: _visitSearchCtrl,
                            onChanged: (v) =>
                                setState(() => _visitSearchQuery = v),
                            decoration: InputDecoration(
                              hintText: 'বাসা বা ট্রানজেকশন আইডি খুঁজুন...',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 19,
                              ),
                              isDense: true,
                              filled: true,
                              fillColor: cardBg,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFC2410C), Color(0xFFEA580C)],
                            ),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.home_work_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'মোট বাসা ভিজিট আবেদন',
                                      style: TextStyle(
                                        color: Color(0xFFFFEDD5),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${PartnerFinanceService.toBn(filteredVisits.length)}টি আবেদন',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (filteredVisits.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: Text(
                                'এখনো কোনো বাসা ভিজিট আবেদন নেই',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: mutedCol,
                                ),
                              ),
                            ),
                          )
                        else
                          ...filteredVisits.map((v) {
                            final txId = (v['txId'] ?? '').toString();
                            final rent =
                                (v['rent'] as num?)?.toDouble() ?? 0.0;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: borderCol),
                              ),
                              child: InkWell(
                                onTap: () => _showTransactionVoucherDialog(
                                  context,
                                  title: 'বাসা ভিজিট আবেদন ভাউচার',
                                  txId: txId,
                                  amount: rent,
                                  rows: [
                                    ('বাসা', (v['title'] ?? '').toString()),
                                    ('এলাকা', (v['location'] ?? '').toString()),
                                    (
                                      'মাসিক ভাড়া',
                                      PartnerFinanceService.formatTaka(rent),
                                    ),
                                    (
                                      'ভিজিটের তারিখ',
                                      (v['visitDate'] ?? '').toString(),
                                    ),
                                    ('সময়', (v['timeSlot'] ?? '').toString()),
                                    ('মালিক', (v['owner'] ?? '').toString()),
                                    ('স্ট্যাটাস', 'ভিজিট আবেদন গৃহীত'),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          txId,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: orange,
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          '${PartnerFinanceService.formatTaka(rent)} / মাস',
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: orange,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      (v['title'] ?? '').toString(),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${v['location']} • ভিজিট: ${v['visitDate']}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: mutedCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ],
                    );
                  },
                ),
              )
            else ...[
            // Search & Budget Range Filter Card
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'এলাকা বা বাসার ধরন খুঁজুন...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 19),
                        isDense: true,
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF151E32)
                            : const Color(0xFFF8FAFC),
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
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.tune_rounded, size: 17, color: orange),
                        const SizedBox(width: 6),
                        const Text(
                          'ভাড়ার রেঞ্জ:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${PartnerFinanceService.formatTaka(_minRent)} - ${PartnerFinanceService.formatTaka(_maxRent)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: orange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _minRentCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (v) {
                              final parsed = double.tryParse(v.trim()) ?? 0;
                              _setRentBounds(
                                parsed,
                                _maxRent < parsed ? parsed : _maxRent,
                                syncText: false,
                              );
                            },
                            decoration: InputDecoration(
                              labelText: 'সর্বনিম্ন (৳)',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 9,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _maxRentCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (v) {
                              final parsed =
                                  double.tryParse(v.trim()) ?? 500000;
                              _setRentBounds(
                                _minRent > parsed ? 0 : _minRent,
                                parsed,
                                syncText: false,
                              );
                            },
                            decoration: InputDecoration(
                              labelText: 'সর্বোচ্চ (৳)',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 9,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        PopupMenuButton<String>(
                          tooltip: 'বাসার ধরন ফিল্টার',
                          initialValue: _selectedType,
                          onSelected: (val) =>
                              setState(() => _selectedType = val),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'সব', child: Text('সব ধরন')),
                            PopupMenuItem(
                              value: 'ফ্যামিলি',
                              child: Text('ফ্যামিলি'),
                            ),
                            PopupMenuItem(
                              value: 'ব্যাচেলর',
                              child: Text('ব্যাচেলর'),
                            ),
                            PopupMenuItem(
                              value: 'অফিস স্পেস',
                              child: Text('অফিস স্পেস'),
                            ),
                            PopupMenuItem(
                              value: 'সাবলেট',
                              child: Text('সাবলেট'),
                            ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedType == 'সব'
                                  ? orange.withValues(alpha: 0.1)
                                  : orange,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: orange.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.filter_list_rounded,
                                  size: 16,
                                  color: _selectedType == 'সব'
                                      ? orange
                                      : Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _selectedType == 'সব'
                                      ? 'ধরন'
                                      : _selectedType,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _selectedType == 'সব'
                                        ? orange
                                        : Colors.white,
                                  ),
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
            ),
            // Online vs Booked Summary Row
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryEmerald.withValues(
                          alpha: 0.1,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: PartnerTheme.primaryEmerald.withValues(
                            alpha: 0.25,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: PartnerTheme.primaryEmerald,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'অনলাইনে আছে: ${PartnerFinanceService.toBn(filtered.where((e) => e['booked'] != true).length)}টি',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: orange.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 14,
                            color: orange,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'বুকড হয়েছে: ${PartnerFinanceService.toBn(filtered.where((e) => e['booked'] == true).length)}টি',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: orange,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.home_work_outlined,
                            size: 44,
                            color: mutedCol,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'এই রেঞ্জে কোনো বাসা পাওয়া যায়নি',
                            style: TextStyle(fontSize: 13, color: mutedCol),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () {
                              _setRentBounds(0, 50000);
                              setState(() => _selectedType = 'সব');
                              AppLocationStore.save(
                                'সব বিভাগ',
                                'সব জেলা',
                                'সব উপজেলা',
                              );
                            },
                            child: const Text('ফিল্টার রিসেট করুন'),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 0.72,
                          ),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final item = filtered[i];
                        final rent = (item['rent'] as num).toDouble();
                        final isBooked = item['booked'] == true;
                        return InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () async {
                            final visit = await Navigator.push<
                              Map<String, dynamic>
                            >(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    _HouseRentDetailPage(listing: item),
                              ),
                            );
                            if (visit != null && mounted) {
                              setState(() {
                                _visits.insert(0, visit);
                                _activeTab = 1;
                              });
                              await _saveVisits();
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: borderCol),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Compact Photo Header with Status Badge
                                Expanded(
                                  child: Container(
                                    width: double.infinity,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: isBooked
                                            ? [
                                                const Color(0xFF64748B)
                                                    .withValues(alpha: 0.2),
                                                const Color(0xFF94A3B8)
                                                    .withValues(alpha: 0.1),
                                              ]
                                            : [
                                                orange.withValues(alpha: 0.18),
                                                PartnerTheme.primaryBlue
                                                    .withValues(alpha: 0.08),
                                              ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Stack(
                                      children: [
                                        Center(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.home_work_rounded,
                                                size: 30,
                                                color: isBooked
                                                    ? const Color(0xFF64748B)
                                                    : orange,
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                '৪টি ছবি দেখুন',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: isBooked
                                                      ? const Color(0xFF64748B)
                                                      : orange,
                                                ),
                                              ),
                                            ],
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
                                              color: isBooked
                                                  ? const Color(0xFFDC2626)
                                                  : PartnerTheme.primaryEmerald,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              isBooked ? 'বুকড' : 'অনলাইন',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 5,
                                          right: 5,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.5,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              item['type'].toString(),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  item['title'].toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item['location'].toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: mutedCol,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${PartnerFinanceService.formatTaka(rent)} / মাস',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: orange,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            ],
          ],
        ),
      ),
    );
  }
}


class _HouseVisitRequestPage extends StatefulWidget {
  final Map<String, dynamic> listing;
  const _HouseVisitRequestPage({required this.listing});

  @override
  State<_HouseVisitRequestPage> createState() => _HouseVisitRequestPageState();
}

class _HouseVisitRequestPageState extends State<_HouseVisitRequestPage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  final TextEditingController _noteCtrl = TextEditingController();
  DateTime _visitDate = DateTime.now().add(const Duration(days: 1));
  String _timeSlot = 'বিকাল (৪টা - ৬টা)';

  @override
  void initState() {
    super.initState();
    final acc = AuthService.cachedAccount;
    _nameCtrl = TextEditingController(text: acc?.name ?? '');
    _phoneCtrl = TextEditingController(text: acc?.phone ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final phoneDigits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (_nameCtrl.text.trim().isEmpty || phoneDigits.length != 11) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('অনুগ্রহ করে নাম ও ১১ সংখ্যার মোবাইল নম্বর দিন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    Navigator.of(context).pop(<String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'phone': phoneDigits,
      'visitDate': PartnerFinanceService.formatBnDate(_visitDate),
      'timeSlot': _timeSlot,
      'note': _noteCtrl.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.listing;
    final rent = (item['rent'] as num).toDouble();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const orange = Color(0xFFEA580C);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'বাসা ভিজিটের আবেদন',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEA580C), Color(0xFFF97316)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['title'].toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item['location']} • ${PartnerFinanceService.formatTaka(rent)} / মাস',
                  style: const TextStyle(
                    color: Color(0xFFFFEDD5),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'মালিক: ${item['owner']}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'আবেদনকারীর তথ্য',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'আপনার নাম *',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  decoration: InputDecoration(
                    labelText: 'মোবাইল নম্বর (১১ সংখ্যা) *',
                    hintText: '01XXXXXXXXX',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _visitDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 60)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _visitDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: borderCol),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: orange,
                        ),
                        const SizedBox(width: 9),
                        Text(
                          'ভিজিটের তারিখ: ${PartnerFinanceService.formatBnDate(_visitDate)}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'পছন্দের সময় নির্বাচন করুন',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: mutedCol,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final slot in const [
                      'সকাল (১০টা - ১২টা)',
                      'দুপুর (২টা - ৪টা)',
                      'বিকাল (৪টা - ৬টা)',
                    ])
                      ChoiceChip(
                        label: Text(
                          slot,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _timeSlot == slot,
                        selectedColor: orange,
                        labelStyle: TextStyle(
                          color: _timeSlot == slot ? Colors.white : null,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => setState(() => _timeSlot = slot),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'অতিরিক্ত নোট (ঐচ্ছিক)',
                    hintText: 'যেমন: ফ্যামিলি মেম্বার সংখ্যা বা বিশেষ কোনো প্রশ্ন',
                    prefixIcon: const Icon(Icons.note_outlined),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: borderCol)),
          ),
          child: SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text(
                'ভিজিট আবেদন নিশ্চিত করুন',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _TourSeatStore {
  static const String _prefKey = 'priyodeal_tour_booked_seats_v1';
  static const Set<String> _defaultDemoBooked = {
    'A1',
    'A2',
    'B3',
    'C2',
    'D4',
    'F1',
    'G3',
    'H2',
  };

  static Future<Set<String>> loadForPackage(String pkgId) async {
    final result = Set<String>.from(_defaultDemoBooked);
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded[pkgId] is List) {
          for (final s in (decoded[pkgId] as List)) {
            final code = s.toString().trim();
            if (code.isNotEmpty) result.add(code);
          }
        }
      }
    } catch (_) {}
    return result;
  }

  static Future<void> bookSeats(String pkgId, List<String> seats) async {
    if (seats.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      final Map<String, dynamic> map = (raw != null && raw.isNotEmpty)
          ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
          : <String, dynamic>{};
      final existing = <String>{
        ..._defaultDemoBooked,
        if (map[pkgId] is List)
          ...(map[pkgId] as List).map((e) => e.toString()),
      };
      existing.addAll(seats);
      map[pkgId] = existing.toList();
      await prefs.setString(_prefKey, jsonEncode(map));
    } catch (_) {}
  }
}

class _TourPackageDetailPage extends StatefulWidget {
  final Map<String, dynamic> pkg;
  final List<Map<String, dynamic>> allPackages;
  const _TourPackageDetailPage({
    required this.pkg,
    this.allPackages = const [],
  });

  @override
  State<_TourPackageDetailPage> createState() => _TourPackageDetailPageState();
}

class _TourPackageDetailPageState extends State<_TourPackageDetailPage> {
  static const List<List<String>> _seatRows = [
    ['A1', 'A2', 'A3', 'A4'],
    ['B1', 'B2', 'B3', 'B4'],
    ['C1', 'C2', 'C3', 'C4'],
    ['D1', 'D2', 'D3', 'D4'],
    ['E1', 'E2', 'E3', 'E4'],
    ['F1', 'F2', 'F3', 'F4'],
    ['G1', 'G2', 'G3', 'G4'],
    ['H1', 'H2', 'H3', 'H4'],
    ['I1', 'I2', 'I3', 'I4'],
    ['J1', 'J2', 'J3', 'J4'],
  ];

  // Loaded & persisted booked seats per package (locked so nobody can re-book)
  Set<String> _bookedSeats = Set<String>.from(_TourSeatStore._defaultDemoBooked);
  final Set<String> _selectedSeats = {};
  String _packageType = 'সিঙ্গেল'; // সিঙ্গেল | কাপল

  @override
  void initState() {
    super.initState();
    _loadBookedSeats();
  }

  Future<void> _loadBookedSeats() async {
    final pkgId = (widget.pkg['id'] ?? widget.pkg['title']).toString();
    final loaded = await _TourSeatStore.loadForPackage(pkgId);
    if (mounted) {
      setState(() {
        _bookedSeats = loaded;
        _selectedSeats.removeWhere(_bookedSeats.contains);
      });
    }
  }

  void _toggleSeat(String seat) {
    if (_bookedSeats.contains(seat)) return;
    setState(() {
      if (_selectedSeats.contains(seat)) {
        _selectedSeats.remove(seat);
      } else {
        _selectedSeats.add(seat);
      }
    });
  }

  Future<void> _proceedToBooking() async {
    if (_selectedSeats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('অনুগ্রহ করে প্রথমে সিট প্ল্যান থেকে সিট নির্বাচন করুন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    if (_packageType == 'কাপল' && _selectedSeats.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('কাপল প্যাকেজের জন্য কমপক্ষে ২টি সিট নির্বাচন করুন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    final seatsList = _selectedSeats.toList()..sort();
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _TourBookingFormPage(
          pkg: widget.pkg,
          initialSeats: seatsList,
          initialPackageType: _packageType,
        ),
      ),
    );
    if (res != null && mounted) {
      Navigator.of(context).pop(res);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pkg = widget.pkg;
    final price = (pkg['price'] as num).toDouble();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const purple = Color(0xFF7C3AED);

    final totalSeats = _seatRows.length * 4;
    final availableCount = totalSeats - _bookedSeats.length;
    final effectiveCount = _selectedSeats.isEmpty
        ? (_packageType == 'কাপল' ? 2 : 1)
        : _selectedSeats.length;
    final coupleRate = (price * 1.15).roundToDouble();
    final unitRate = _packageType == 'কাপল' ? coupleRate : price;
    final totalFare = unitRate * effectiveCount;

    Widget seatTile(String code) {
      final booked = _bookedSeats.contains(code);
      final selected = _selectedSeats.contains(code);
      return Expanded(
        child: InkWell(
          onTap: booked ? null : () => _toggleSeat(code),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 40,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: booked
                  ? const Color(0xFFEF4444).withValues(alpha: 0.16)
                  : selected
                  ? purple
                  : (isDark ? const Color(0xFF151E32) : const Color(0xFFF8FAFC)),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: booked
                    ? const Color(0xFFEF4444).withValues(alpha: 0.45)
                    : selected
                    ? purple
                    : borderCol,
                width: selected ? 1.5 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.event_seat_rounded,
                  size: 14,
                  color: booked
                      ? const Color(0xFFDC2626)
                      : selected
                      ? Colors.white
                      : PartnerTheme.primaryEmerald,
                ),
                Text(
                  code,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: booked
                        ? const Color(0xFFDC2626)
                        : selected
                        ? Colors.white
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ট্যুর প্যাকেজের বিস্তারিত',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 110),
        children: [
          // Destination Hero Banner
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
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        pkg['category'].toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: Color(0xFFFBBF24),
                          ),
                          SizedBox(width: 3),
                          Text(
                            '৪.৮ রেটিং',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  pkg['title'].toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${pkg['agency']} • ${pkg['location']} • ${pkg['duration']}',
                  style: const TextStyle(
                    color: Color(0xFFEDE9FE),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Clickable Organizer Profile & Rating Card
          InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () async {
              final agency = pkg['agency'].toString();
              final orgPackages = widget.allPackages
                  .where((p) => p['agency'].toString() == agency)
                  .toList();
              final res = await Navigator.of(context)
                  .push<Map<String, dynamic>>(
                    MaterialPageRoute(
                      builder: (_) => _TourOrganizerProfilePage(
                        organizerName: agency,
                        packages: orgPackages.isNotEmpty
                            ? orgPackages
                            : [pkg],
                        allPackages: widget.allPackages.isNotEmpty
                            ? widget.allPackages
                            : [pkg],
                      ),
                    ),
                  );
              if (res != null && context.mounted) {
                Navigator.of(context).pop(res);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: purple.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: purple.withValues(alpha: 0.22)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: purple.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.travel_explore_rounded,
                      size: 20,
                      color: purple,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pkg['agency'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'অর্গানাইজার প্রোফাইল, সব প্যাকেজ ও রেটিং দেখুন',
                          style: TextStyle(fontSize: 10.5, color: mutedCol),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: Color(0xFFD97706),
                        ),
                        SizedBox(width: 2),
                        Text(
                          '৪.৮',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: purple,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Package Details & Price Card
          Container(
            padding: const EdgeInsets.all(14),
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
                    Text(
                      '${PartnerFinanceService.formatTaka(price)} / জনপ্রতি',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                    const Spacer(),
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
                      child: Text(
                        'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(price * 0.02)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryEmerald,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 18),
                const Text(
                  'প্যাকেজের ধরন নির্বাচন করুন',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final opt in [
                      (
                        'সিঙ্গেল',
                        Icons.person_outline_rounded,
                        '${PartnerFinanceService.formatTaka(price)} / জন',
                      ),
                      (
                        'কাপল',
                        Icons.people_outline_rounded,
                        '${PartnerFinanceService.formatTaka(coupleRate)} / জন',
                      ),
                    ])
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: opt.$1 == 'সিঙ্গেল' ? 8 : 0,
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                setState(() => _packageType = opt.$1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: _packageType == opt.$1
                                    ? purple.withValues(alpha: 0.12)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _packageType == opt.$1
                                      ? purple
                                      : borderCol,
                                  width: _packageType == opt.$1 ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    opt.$2,
                                    size: 18,
                                    color: _packageType == opt.$1
                                        ? purple
                                        : mutedCol,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          opt.$1,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: _packageType == opt.$1
                                                ? purple
                                                : null,
                                          ),
                                        ),
                                        Text(
                                          opt.$3,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: mutedCol,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 18),
                const Text(
                  'প্যাকেজের সুবিধাসমূহ',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  pkg['includes'].toString(),
                  style: TextStyle(fontSize: 13, color: mutedCol),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Interactive Live Seat Plan Card
          Container(
            padding: const EdgeInsets.all(14),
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
                    const Icon(Icons.event_seat_rounded, color: purple, size: 20),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'সিট প্ল্যান (সিট নির্বাচন করুন)',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'ফাঁকা: ${PartnerFinanceService.toBn(availableCount)}টি • বুকড: ${PartnerFinanceService.toBn(_bookedSeats.length)}টি',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: mutedCol,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Legend
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _seatLegend(
                      PartnerTheme.primaryEmerald,
                      'ফাঁকা সিট',
                      borderCol,
                    ),
                    _seatLegend(purple, 'নির্বাচিত', purple),
                    _seatLegend(
                      const Color(0xFFDC2626),
                      'বুকড সিট',
                      const Color(0xFFEF4444),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Driver indicator
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: borderCol.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.directions_bus_rounded, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'ড্রাইভার',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // 2 + aisle + 2 seat grid
                ..._seatRows.map(
                  (row) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        seatTile(row[0]),
                        seatTile(row[1]),
                        const SizedBox(width: 24),
                        seatTile(row[2]),
                        seatTile(row[3]),
                      ],
                    ),
                  ),
                ),
                if (_selectedSeats.isNotEmpty) ...[
                  const Divider(height: 18),
                  Text(
                    'নির্বাচিত সিট: ${(_selectedSeats.toList()..sort()).join(', ')} (${PartnerFinanceService.toBn(_selectedSeats.length)}টি)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: purple,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: borderCol)),
          ),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'মোট (${PartnerFinanceService.toBn(effectiveCount)} সিট)',
                    style: TextStyle(fontSize: 11, color: mutedCol),
                  ),
                  Text(
                    PartnerFinanceService.formatTaka(totalFare),
                    style: const TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      color: PartnerTheme.primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _proceedToBooking,
                    icon: const Icon(Icons.check_circle_rounded, size: 19),
                    label: const Text(
                      'বুকিং পেজে যান',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: purple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _seatLegend(Color iconCol, String label, Color border) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.event_seat_rounded, size: 15, color: iconCol),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: iconCol,
          ),
        ),
      ],
    );
  }
}

class _TourBookingFormPage extends StatefulWidget {
  final Map<String, dynamic> pkg;
  final List<String> initialSeats;
  final String initialPackageType;

  const _TourBookingFormPage({
    required this.pkg,
    this.initialSeats = const [],
    this.initialPackageType = 'সিঙ্গেল',
  });

  @override
  State<_TourBookingFormPage> createState() => _TourBookingFormPageState();
}

class _TourBookingFormPageState extends State<_TourBookingFormPage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  final TextEditingController _noteCtrl = TextEditingController();
  late int _persons;
  late String _packageType;
  DateTime _travelDate = DateTime.now().add(const Duration(days: 3));
  String _payMethod = 'অনলাইন পেমেন্ট (বিকাশ)';

  @override
  void initState() {
    super.initState();
    final acc = AuthService.cachedAccount;
    _nameCtrl = TextEditingController(text: acc?.name ?? '');
    _phoneCtrl = TextEditingController(text: acc?.phone ?? '');
    _packageType = widget.initialPackageType;
    _persons = widget.initialSeats.isNotEmpty
        ? widget.initialSeats.length
        : (_packageType == 'কাপল' ? 2 : 1);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final phoneDigits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (_nameCtrl.text.trim().isEmpty || phoneDigits.length != 11) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('অনুগ্রহ করে নাম ও ১১ সংখ্যার মোবাইল নম্বর দিন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    final unitPrice = (widget.pkg['price'] as num).toDouble();
    final effectiveUnit =
        _packageType == 'কাপল' ? (unitPrice * 1.15).roundToDouble() : unitPrice;
    Navigator.of(context).pop(<String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'phone': phoneDigits,
      'packageType': _packageType,
      'persons': _persons,
      'seats': widget.initialSeats.join(', '),
      'travelDate': PartnerFinanceService.formatBnDate(_travelDate),
      'paymentMethod': _payMethod,
      'total': effectiveUnit * _persons,
      'note': _noteCtrl.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final pkg = widget.pkg;
    final unitPrice = (pkg['price'] as num).toDouble();
    final effectiveUnit =
        _packageType == 'কাপল' ? (unitPrice * 1.15).roundToDouble() : unitPrice;
    final total = effectiveUnit * _persons;
    final cashback = total * 0.02;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const purple = Color(0xFF7C3AED);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ট্যুর বুকিং কনফার্ম করুন',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF5B21B6), Color(0xFF7C3AED)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pkg['title'].toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${pkg['agency']} • ${pkg['duration']}',
                  style: const TextStyle(
                    color: Color(0xFFEDE9FE),
                    fontSize: 12,
                  ),
                ),
                if (widget.initialSeats.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'নির্বাচিত সিট: ${widget.initialSeats.join(', ')}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'যাত্রীর তথ্য',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final pt in const ['সিঙ্গেল', 'কাপল'])
                      ChoiceChip(
                        label: Text(
                          pt,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _packageType == pt,
                        selectedColor: purple,
                        labelStyle: TextStyle(
                          color: _packageType == pt ? Colors.white : null,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => setState(() {
                          _packageType = pt;
                          if (pt == 'কাপল' && _persons < 2) _persons = 2;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'যাত্রীর নাম *',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  decoration: InputDecoration(
                    labelText: 'মোবাইল নম্বর (১১ সংখ্যা) *',
                    hintText: '01XXXXXXXXX',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text(
                      'যাত্রীর সংখ্যা',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _persons > 1
                          ? () => setState(() => _persons--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    Text(
                      PartnerFinanceService.toBn(_persons),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _persons++),
                      icon: const Icon(
                        Icons.add_circle_rounded,
                        color: purple,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _travelDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _travelDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: borderCol),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: purple,
                        ),
                        const SizedBox(width: 9),
                        Text(
                          'ভ্রমণের তারিখ: ${PartnerFinanceService.formatBnDate(_travelDate)}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'পেমেন্ট পদ্ধতি',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: mutedCol,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in const [
                      'অনলাইন পেমেন্ট (বিকাশ)',
                      'অনলাইন পেমেন্ট (নগদ)',
                      'অফিস / ক্যাশ পেমেন্ট',
                    ])
                      ChoiceChip(
                        label: Text(m, style: const TextStyle(fontSize: 11.5)),
                        selected: _payMethod == m,
                        selectedColor: purple,
                        labelStyle: TextStyle(
                          color: _payMethod == m ? Colors.white : null,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => setState(() => _payMethod = m),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _noteCtrl,
                  decoration: InputDecoration(
                    labelText: 'অতিরিক্ত নোট (ঐচ্ছিক)',
                    prefixIcon: const Icon(Icons.note_outlined),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PartnerTheme.primaryEmerald.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Text(
                  'মোট ভাড়া: ${PartnerFinanceService.formatTaka(total)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: PartnerTheme.primaryBlue,
                  ),
                ),
                const Spacer(),
                Text(
                  'ক্যাশব্যাক ${PartnerFinanceService.formatTaka(cashback)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PartnerTheme.primaryEmerald,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: borderCol)),
          ),
          child: SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _confirm,
              icon: const Icon(Icons.check_circle_rounded),
              label: Text(
                'বুকিং কনফার্ম করুন (${PartnerFinanceService.formatTaka(total)})',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: purple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _TourOrganizerProfilePage extends StatefulWidget {
  final String organizerName;
  final List<Map<String, dynamic>> packages;
  final List<Map<String, dynamic>> allPackages;

  const _TourOrganizerProfilePage({
    required this.organizerName,
    required this.packages,
    required this.allPackages,
  });

  @override
  State<_TourOrganizerProfilePage> createState() =>
      _TourOrganizerProfilePageState();
}

class _TourOrganizerProfilePageState extends State<_TourOrganizerProfilePage> {
  final List<Map<String, dynamic>> _reviews = [
    {
      'name': 'মাহমুদুল ইসলাম',
      'rating': 5,
      'comment': 'অর্গানাইজারের ব্যবস্থাপনা দারুণ ছিল, হোটেল ও গাড়ি দুটোই খুব ভালো।',
      'date': '২ দিন আগে',
    },
    {
      'name': 'ফারহানা রহমান',
      'rating': 5,
      'comment': 'ফ্যামিলি নিয়ে নিরাপদে ঘুরে এসেছি—সময়মতো সব সার্ভিস পেয়েছি।',
      'date': '৫ দিন আগে',
    },
    {
      'name': 'নাহিদ হাসান',
      'rating': 4,
      'comment': 'খাবার ও গাইড সার্ভিস বেশ ভালো ছিল।',
      'date': '১ সপ্তাহ আগে',
    },
  ];

  double get _avgRating {
    if (_reviews.isEmpty) return 4.8;
    final sum = _reviews.fold<int>(
      0,
      (s, r) => s + ((r['rating'] as num?)?.toInt() ?? 5),
    );
    return sum / _reviews.length;
  }

  Future<void> _openRateDialog() async {
    int stars = 5;
    final ctrl = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${widget.organizerName} — রেটিং ও রিভিউ দিন',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final idx = i + 1;
                    return IconButton(
                      onPressed: () => setSheet(() => stars = idx),
                      icon: Icon(
                        idx <= stars
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 34,
                        color: const Color(0xFFF59E0B),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'ট্যুর অর্গানাইজার সম্পর্কে আপনার মতামত লিখুন...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('রিভিউ সাবমিট করুন'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true && mounted) {
      final acc = AuthService.cachedAccount;
      setState(() {
        _reviews.insert(0, {
          'name': (acc?.name.isNotEmpty == true) ? acc!.name : 'যাত্রী',
          'rating': stars,
          'comment': ctrl.text.trim().isNotEmpty
              ? ctrl.text.trim()
              : 'চমৎকার ভ্রমণ অভিজ্ঞতা!',
          'date': 'এইমাত্র',
        });
      });
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const purple = Color(0xFF7C3AED);
    final ratingBn = _avgRating
        .toStringAsFixed(1)
        .replaceAllMapped(
          RegExp(r'\d'),
          (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)],
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ট্যুর অর্গানাইজার প্রোফাইল',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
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
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.travel_explore_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  widget.organizerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.verified_rounded,
                                color: Color(0xFF86EFAC),
                                size: 17,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFFBBF24),
                                size: 16,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '$ratingBn (${PartnerFinanceService.toBn(_reviews.length)} রিভিউ)',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '• ${PartnerFinanceService.toBn(widget.packages.length)}টি প্যাকেজ',
                                style: const TextStyle(
                                  color: Color(0xFFEDE9FE),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openRateDialog,
                    icon: const Icon(
                      Icons.star_outline_rounded,
                      size: 17,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'অর্গানাইজারকে রেটিং ও রিভিউ দিন',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'এই অর্গানাইজারের সব ট্যুর প্যাকেজ',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemCount: widget.packages.length,
            itemBuilder: (_, i) {
              final p = widget.packages[i];
              final price = (p['price'] as num).toDouble();
              return InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () async {
                  final res = await Navigator.of(context)
                      .push<Map<String, dynamic>>(
                        MaterialPageRoute(
                          builder: (_) => _TourPackageDetailPage(
                            pkg: p,
                            allPackages: widget.allPackages,
                          ),
                        ),
                      );
                  if (res != null && context.mounted) {
                    Navigator.of(context).pop(res);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF5B21B6), Color(0xFF7C3AED)],
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.flight_takeoff_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                p['duration'].toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        p['title'].toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        p['location'].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: mutedCol),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        PartnerFinanceService.formatTaka(price),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: purple,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Text(
                'যাত্রীদের রিভিউ ও রেটিং',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '★ $ratingBn',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFD97706),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._reviews.map((r) {
            final stars = (r['rating'] as num?)?.toInt() ?? 5;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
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
                      Text(
                        r['name'].toString(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: List.generate(
                          5,
                          (i) => Icon(
                            i < stars
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            size: 14,
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    r['comment'].toString(),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    r['date'].toString(),
                    style: TextStyle(fontSize: 10.5, color: mutedCol),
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
