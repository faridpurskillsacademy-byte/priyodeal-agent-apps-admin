import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../services/business_category_service.dart';
import '../theme/app_theme.dart';
import '../widgets/business_category_dropdown.dart';

/// Partner Application Form accessible from Profile ("পার্টনার আবেদন").
/// Styled with the clean icon-left business profile layout and includes
/// business details, logo & trade license photo uploads, bank/merchant/phone,
/// website/TIN/BIN/trade license number, description, and cascading
/// Division -> District -> Upazila selectors.
class PartnerApplicationScreen extends StatefulWidget {
  const PartnerApplicationScreen({super.key});

  @override
  State<PartnerApplicationScreen> createState() =>
      _PartnerApplicationScreenState();
}

class _PartnerApplicationScreenState extends State<PartnerApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _phone1Ctrl = TextEditingController();
  final _phone2Ctrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _tradeLicenseNoCtrl = TextEditingController();
  final _tinCtrl = TextEditingController();
  final _binCtrl = TextEditingController();
  final _bankAccountCtrl = TextEditingController();
  final _merchantNumberCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();

  String _businessType = 'মুদি ও সুপার শপ';
  int? _selectedCategoryId;
  bool _showForm = false;
  String? _logoPhotoPath;
  String? _tradeLicensePhotoPath;
  String? _selectedDivision;
  String? _selectedDistrict;
  String? _selectedUpazila;
  bool _submitting = false;
  bool _loadingStatus = true;
  Map<String, dynamic>? _submittedApp;

  static const String _prefKey = 'partner_application_record_v1';

  @override
  void initState() {
    super.initState();
    _loadExistingApplication();
  }

  Future<void> _loadExistingApplication() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _submittedApp = decoded;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingStatus = false);
  }

  Future<void> _saveSubmittedLocally(Map<String, dynamic> payload) async {
    final record = <String, dynamic>{
      ...payload,
      'status': 'pending',
      'submitted_at': DateTime.now().toIso8601String(),
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode(record));
    } catch (_) {}
    if (mounted) {
      setState(() {
        _submittedApp = record;
        _submitting = false;
      });
    }
  }

  static const Map<String, Map<String, List<String>>> _bdLocations = {
    'ঢাকা': {
      'ঢাকা': ['ধানমন্ডি', 'গুলশান', 'মিরপুর', 'উত্তরা', 'মোহাম্মদপুর', 'সাভার', 'কেরানীগঞ্জ', 'ধামরাই'],
      'গাজীপুর': ['গাজীপুর সদর', 'টঙ্গী', 'কালিয়াকৈর', 'শ্রীপুর', 'কাপাসিয়া'],
      'নারায়ণগঞ্জ': ['নারায়ণগঞ্জ সদর', 'ফতুল্লা', 'সিদ্ধিরগঞ্জ', 'রূপগঞ্জ', 'সোনারগাঁও'],
      'টাঙ্গাইল': ['টাঙ্গাইল সদর', 'মির্জাপুর', 'সখিপুর', 'কালিহাতী', 'মধুপুর'],
      'নরসিংদী': ['নরসিংদী সদর', 'মাধবদী', 'পলাশ', 'শিবপুর', 'রায়পুরা'],
      'ফরিদপুর': ['ফরিদপুর সদর', 'ভাঙ্গা', 'বোয়ালমারী', 'নগরকান্দা'],
    },
    'চট্টগ্রাম': {
      'চট্টগ্রাম': ['কোতোয়ালী', 'পাঁচলাইশ', 'হালিশহর', 'পতেঙ্গা', 'সীতাকুণ্ড', 'হাটহাজারী', 'পটিয়া'],
      'কক্সবাজার': ['কক্সবাজার সদর', 'চকরিয়া', 'উখিয়া', 'টেকনাফ', 'রামু'],
      'কুমিল্লা': ['কুমিল্লা সদর', 'চৌদ্দগ্রাম', 'দাউদকান্দি', 'লাকসাম', 'দেবিদ্বার'],
      'নোয়াখালী': ['নোয়াখালী সদর', 'বেগমগঞ্জ', 'চাটখিল', 'কোম্পানীগঞ্জ', 'সোনাইমুড়ী'],
      'ফেনী': ['ফেনী সদর', 'ছাগলনাইয়া', 'দাগনভূঞা', 'সোনাগাজী'],
    },
    'রাজশাহী': {
      'রাজশাহী': ['বোয়ালিয়া', 'রাজপাড়া', 'পবা', 'গোদাগাড়ী', 'বাঘা', 'পুঠিয়া'],
      'বগুড়া': ['বগুড়া সদর', 'শেরপুর', 'শিবগঞ্জ', 'সোনাতলা', 'ধুনট'],
      'পাবনা': ['পাবনা সদর', 'ঈশ্বরদী', 'বেড়া', 'সাঁথিয়া', 'সুজানগর'],
      'সিরাজগঞ্জ': ['সিরাজগঞ্জ সদর', 'উল্লাপাড়া', 'শাহজাদপুর', 'কাজীপুর'],
      'নাটোর': ['নাটোর সদর', 'সিংড়া', 'বড়াইগ্রাম', 'লালপুর'],
    },
    'খুলনা': {
      'খুলনা': ['খুলনা সদর', 'সোনাডাঙ্গা', 'খালিশপুর', 'ডুমুরিয়া', 'রূপসা'],
      'যশোর': ['যশোর সদর', 'বেনাপোল / শার্শা', 'ঝিকরগাছা', 'অভয়নগর', 'মনিরামপুর'],
      'সাতক্ষীরা': ['সাতক্ষীরা সদর', 'কলারোয়া', 'তালা', 'শ্যামনগর'],
      'কুষ্টিয়া': ['কুষ্টিয়া সদর', 'কুমারখালী', 'ভেড়ামারা', 'দৌলতপুর'],
    },
    'সিলেট': {
      'সিলেট': ['সিলেট সদর', 'বিয়ানীবাজার', 'গোলাপগঞ্জ', 'বিশ্বনাথ', 'জকিগঞ্জ'],
      'মৌলভীবাজার': ['মৌলভীবাজার সদর', 'শ্রীমঙ্গল', 'কুলাউড়া', 'কমলগঞ্জ'],
      'হবিগঞ্জ': ['হবিগঞ্জ সদর', 'মাধবপুর', 'চুনারুঘাট', 'নবীগঞ্জ'],
      'সুনামগঞ্জ': ['সুনামগঞ্জ সদর', 'ছাতক', 'জগন্নাথপুর', 'দিরাই'],
    },
    'রংপুর': {
      'রংপুর': ['রংপুর সদর', 'মিঠাপুকুর', 'পীরগঞ্জ', 'বদরগঞ্জ', 'কাউনিয়া'],
      'দিনাজপুর': ['দিনাজপুর সদর', 'বীরগঞ্জ', 'পার্বতীপুর', 'ফুলবাড়ী'],
      'নীলফামারী': ['নীলফামারী সদর', 'সৈয়দপুর', 'জলঢাকা', 'ডোমার'],
      'কুড়িগ্রাম': ['কুড়িগ্রাম সদর', 'উলিপুর', 'নাগেশ্বরী', 'চিলমারী'],
    },
    'বরিশাল': {
      'বরিশাল': ['বরিশাল সদর', 'বাকেরগঞ্জ', 'উজিরপুর', 'বানারীপাড়া', 'গৌরনদী'],
      'পটুয়াখালী': ['পটুয়াখালী সদর', 'কলাপাড়া', 'গলাচিপা', 'বাউফল'],
      'ভোলা': ['ভোলা সদর', 'চরফ্যাশন', 'লালমোহন', 'বোরহানউদ্দিন'],
      'পিরোজপুর': ['পিরোজপুর সদর', 'মঠবাড়িয়া', 'ভান্ডারিয়া', 'স্বরূপকাঠী'],
    },
    'ময়মনসিংহ': {
      'ময়মনসিংহ': ['ময়মনসিংহ সদর', 'ত্রিশাল', 'ভালুকা', 'মুক্তাগাছা', 'গফরগাঁও'],
      'জামালপুর': ['জামালপুর সদর', 'সরিষাবাড়ী', 'মেলান্দহ', 'ইসলামপুর'],
      'নেত্রকোনা': ['নেত্রকোনা সদর', 'কেন্দুয়া', 'মোহনগঞ্জ', 'দুর্গাপুর'],
      'শেরপুর': ['শেরপুর সদর', 'নালিতাবাড়ী', 'নকলা', 'শ্রীবরদী'],
    },
  };

  @override
  void dispose() {
    _businessNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _phone1Ctrl.dispose();
    _phone2Ctrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _websiteCtrl.dispose();
    _tradeLicenseNoCtrl.dispose();
    _tinCtrl.dispose();
    _binCtrl.dispose();
    _bankAccountCtrl.dispose();
    _merchantNumberCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage({required bool isTradeLicense}) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isTradeLicense
                  ? 'ট্রেড লাইসেন্সের ছবি যুক্ত করুন'
                  : 'ব্যবসায়িক লোগো / প্রতিষ্ঠানের ছবি যুক্ত করুন',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, ImageSource.camera),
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
                    onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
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
    if (source == null) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1200,
      );
      if (picked != null && mounted) {
        setState(() {
          if (isTradeLicense) {
            _tradeLicensePhotoPath = picked.path;
          } else {
            _logoPhotoPath = picked.path;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ছবি নির্বাচন করা যায়নি')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    final payload = {
      'business_name': _businessNameCtrl.text.trim(),
      'business_type': _businessType,
      'owner_name': _ownerNameCtrl.text.trim(),
      'phone_1': _phone1Ctrl.text.trim(),
      'phone_2': _phone2Ctrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'division': _selectedDivision ?? '',
      'district': _selectedDistrict ?? '',
      'upazila': _selectedUpazila ?? '',
      'address': _addressCtrl.text.trim(),
      'website': _websiteCtrl.text.trim(),
      'bank_account': _bankAccountCtrl.text.trim(),
      'merchant_number': _merchantNumberCtrl.text.trim(),
      'trade_license_no': _tradeLicenseNoCtrl.text.trim(),
      'tin_number': _tinCtrl.text.trim(),
      'bin_number': _binCtrl.text.trim(),
      'description': _descriptionCtrl.text.trim(),
      'logo_photo': _logoPhotoPath ?? '',
      'trade_license_photo': _tradeLicensePhotoPath ?? '',
    };

    try {
      await ApiService.post('partner-applications', payload);
      await _saveSubmittedLocally(payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('পার্টনার আবেদন সফলভাবে জমা হয়েছে! স্ট্যাটাস: পেন্ডিং'),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
    } catch (_) {
      await _saveSubmittedLocally(payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('পার্টনার আবেদন জমা হয়েছে (পেন্ডিং)'),
          backgroundColor: PartnerTheme.primaryBlue,
        ),
      );
    }
  }

  Widget _iconFieldRow({
    required IconData icon,
    required String label,
    bool requiredField = false,
    required Widget field,
    required bool isDark,
  }) {
    final iconBg = isDark
        ? PartnerTheme.primaryBlue.withValues(alpha: 0.16)
        : const Color(0xFFEEF4FF);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 38,
            height: 38,
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: PartnerTheme.primaryBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    text: label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                      fontFamily: 'NotoSansBengali',
                    ),
                    children: [
                      if (requiredField)
                        const TextSpan(
                          text: ' *',
                          style: TextStyle(color: PartnerTheme.dangerRose),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                field,
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required bool isDark,
    Widget? suffixIcon,
  }) {
    final fill = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 13,
        color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderCol),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderCol),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: PartnerTheme.primaryBlue, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final hasLogo = _logoPhotoPath != null &&
        _logoPhotoPath!.isNotEmpty &&
        File(_logoPhotoPath!).existsSync();
    final hasTradeLicense = _tradeLicensePhotoPath != null &&
        _tradeLicensePhotoPath!.isNotEmpty &&
        File(_tradeLicensePhotoPath!).existsSync();

    final divisions = _bdLocations.keys.toList();
    final districts = _selectedDivision != null
        ? _bdLocations[_selectedDivision]!.keys.toList()
        : <String>[];
    final upazilas = (_selectedDivision != null && _selectedDistrict != null)
        ? (_bdLocations[_selectedDivision]![_selectedDistrict] ?? <String>[])
        : <String>[];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'পার্টনার আবেদন',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            Text(
              'আপনার ব্যবসার তথ্য দিয়ে পার্টনার হিসেবে আবেদন করুন',
              style: TextStyle(
                fontSize: 11,
                color: mutedCol,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Image.asset(
              'assets/images/app_logo.png',
              height: 28,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
      body: _loadingStatus
          ? const Center(child: CircularProgressIndicator())
          : (_submittedApp != null
              ? _buildStatusView(
                  cardBg: cardBg,
                  borderCol: borderCol,
                  mutedCol: mutedCol,
                )
              : (!_showForm
                  ? _buildPartnerIntroView(
                      cardBg: cardBg,
                      borderCol: borderCol,
                      mutedCol: mutedCol,
                    )
                  : Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Logo & Trade License Photo Upload Row
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _pickImage(isTradeLicense: false),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: hasLogo ? PartnerTheme.primaryEmerald : borderCol,
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? PartnerTheme.primaryBlue.withValues(alpha: 0.16)
                                      : const Color(0xFFEAF1FF),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: hasLogo
                                    ? Image.file(File(_logoPhotoPath!), fit: BoxFit.cover)
                                    : const Icon(
                                        Icons.camera_alt_rounded,
                                        color: PartnerTheme.primaryBlue,
                                        size: 26,
                                      ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'ব্যবসায়িক লোগো / ছবি',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: PartnerTheme.primaryBlue,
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
                        onTap: () => _pickImage(isTradeLicense: true),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: hasTradeLicense ? PartnerTheme.primaryEmerald : borderCol,
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? PartnerTheme.primaryBlue.withValues(alpha: 0.16)
                                      : const Color(0xFFEAF1FF),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: hasTradeLicense
                                    ? Image.file(File(_tradeLicensePhotoPath!), fit: BoxFit.cover)
                                    : const Icon(
                                        Icons.assignment_ind_outlined,
                                        color: PartnerTheme.primaryBlue,
                                        size: 26,
                                      ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'ট্রেড লাইসেন্সের ছবি',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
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
                const SizedBox(height: 18),

                // 1. ব্যবসার নাম *
                _iconFieldRow(
                  icon: Icons.storefront_outlined,
                  label: 'ব্যবসার নাম',
                  requiredField: true,
                  isDark: isDark,
                  field: TextFormField(
                    controller: _businessNameCtrl,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'প্রতিষ্ঠানের নাম লিখুন',
                      isDark: isDark,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'প্রতিষ্ঠানের নাম লিখুন'
                        : null,
                  ),
                ),

                // 2. ব্যবসার ধরন / ক্যাটাগরি * (Registration-style Searchable Category Picker)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BusinessCategoryDropdown(
                    bn: true,
                    authStyle: true,
                    selectedId: _selectedCategoryId,
                    onChanged: (id) {
                      setState(() {
                        _selectedCategoryId = id;
                        if (id != null) {
                          final matched = BusinessCategoryService.cached
                              .where((c) => c.id == id)
                              .firstOrNull;
                          if (matched != null) {
                            _businessType = matched.name(bn: true);
                          }
                        }
                      });
                    },
                  ),
                ),

                // 3. মালিকের নাম *
                _iconFieldRow(
                  icon: Icons.person_outline_rounded,
                  label: 'মালিকের নাম',
                  requiredField: true,
                  isDark: isDark,
                  field: TextFormField(
                    controller: _ownerNameCtrl,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'নাম লিখুন',
                      isDark: isDark,
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'মালিকের নাম লিখুন' : null,
                  ),
                ),

                // 4. ফোন ১ *
                _iconFieldRow(
                  icon: Icons.smartphone_rounded,
                  label: 'ফোন ১',
                  requiredField: true,
                  isDark: isDark,
                  field: TextFormField(
                    controller: _phone1Ctrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: '01XXXXXXXXX',
                      isDark: isDark,
                    ),
                    validator: (v) {
                      final raw = (v ?? '').trim();
                      if (raw.isEmpty) return 'ফোন নম্বর লিখুন';
                      if (raw.length < 11) return '১১ ডিজিটের সঠিক ফোন নম্বর দিন';
                      return null;
                    },
                  ),
                ),

                // 5. ফোন ২
                _iconFieldRow(
                  icon: Icons.phone_android_rounded,
                  label: 'ফোন ২',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _phone2Ctrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: '01XXXXXXXXX',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 6. ইমেইল
                _iconFieldRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'ইমেইল',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'example@mail.com',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 7. বিভাগ *
                _iconFieldRow(
                  icon: Icons.map_outlined,
                  label: 'বিভাগ',
                  requiredField: true,
                  isDark: isDark,
                  field: DropdownButtonFormField<String>(
                    key: ValueKey('div_$_selectedDivision'),
                    initialValue: _selectedDivision,
                    isExpanded: true,
                    decoration: _fieldDecoration(
                      hint: 'বিভাগ নির্বাচন করুন',
                      isDark: isDark,
                    ),
                    items: divisions
                        .map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 13))))
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedDivision = v;
                        _selectedDistrict = null;
                        _selectedUpazila = null;
                      });
                    },
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'বিভাগ নির্বাচন করুন' : null,
                  ),
                ),

                // 8. জেলা *
                _iconFieldRow(
                  icon: Icons.location_city_outlined,
                  label: 'জেলা',
                  requiredField: true,
                  isDark: isDark,
                  field: DropdownButtonFormField<String>(
                    key: ValueKey('dist_${_selectedDivision}_$_selectedDistrict'),
                    initialValue: _selectedDistrict,
                    isExpanded: true,
                    decoration: _fieldDecoration(
                      hint: 'জেলা নির্বাচন করুন',
                      isDark: isDark,
                    ),
                    items: districts
                        .map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 13))))
                        .toList(),
                    onChanged: _selectedDivision == null
                        ? null
                        : (v) {
                            setState(() {
                              _selectedDistrict = v;
                              _selectedUpazila = null;
                            });
                          },
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'জেলা নির্বাচন করুন' : null,
                  ),
                ),

                // 9. উপজেলা *
                _iconFieldRow(
                  icon: Icons.place_outlined,
                  label: 'উপজেলা',
                  requiredField: true,
                  isDark: isDark,
                  field: DropdownButtonFormField<String>(
                    key: ValueKey('upa_${_selectedDistrict}_$_selectedUpazila'),
                    initialValue: _selectedUpazila,
                    isExpanded: true,
                    decoration: _fieldDecoration(
                      hint: 'উপজেলা নির্বাচন করুন',
                      isDark: isDark,
                    ),
                    items: upazilas
                        .map((u) => DropdownMenuItem(value: u, child: Text(u, style: const TextStyle(fontSize: 13))))
                        .toList(),
                    onChanged: _selectedDistrict == null
                        ? null
                        : (v) => setState(() => _selectedUpazila = v),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'উপজেলা নির্বাচন করুন' : null,
                  ),
                ),

                // 10. ঠিকানা
                _iconFieldRow(
                  icon: Icons.location_on_outlined,
                  label: 'ঠিকানা',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _addressCtrl,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'দোকানের ঠিকানা লিখুন',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 11. ব্যাংক অ্যাকাউন্ট
                _iconFieldRow(
                  icon: Icons.account_balance_outlined,
                  label: 'ব্যাংক অ্যাকাউন্ট',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _bankAccountCtrl,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'ব্যাংক অ্যাকাউন্ট নম্বর লিখুন',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 12. মার্চেন্ট নম্বর
                _iconFieldRow(
                  icon: Icons.store_outlined,
                  label: 'মার্চেন্ট নম্বর',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _merchantNumberCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'বিকাশ / নগদ মার্চেন্ট নম্বর',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 13. ওয়েবসাইট
                _iconFieldRow(
                  icon: Icons.language_rounded,
                  label: 'ওয়েবসাইট',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _websiteCtrl,
                    keyboardType: TextInputType.url,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'www.website.com',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 14. ট্রেড লাইসেন্স নং
                _iconFieldRow(
                  icon: Icons.assignment_outlined,
                  label: 'ট্রেড লাইসেন্স নং',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _tradeLicenseNoCtrl,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'ট্রেড লাইসেন্স নম্বর লিখুন',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 15. টিআইএন নং
                _iconFieldRow(
                  icon: Icons.description_outlined,
                  label: 'টিআইএন নং',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _tinCtrl,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'TIN Number',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 16. বিআইএন নং
                _iconFieldRow(
                  icon: Icons.confirmation_number_outlined,
                  label: 'বিআইএন নং',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _binCtrl,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'BIN Number',
                      isDark: isDark,
                    ),
                  ),
                ),

                // 17. বিবরণ
                _iconFieldRow(
                  icon: Icons.info_outline_rounded,
                  label: 'বিবরণ',
                  isDark: isDark,
                  field: TextFormField(
                    controller: _descriptionCtrl,
                    maxLines: 3,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    decoration: _fieldDecoration(
                      hint: 'বিবরণ লিখুন...',
                      isDark: isDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ))),
      bottomNavigationBar: (_loadingStatus || _submittedApp != null || !_showForm)
          ? null
          : SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: ElevatedButton.icon(
            onPressed: _submitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: PartnerTheme.primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 19),
            label: Text(
              _submitting ? 'জমা দেওয়া হচ্ছে...' : 'পার্টনার আবেদন জমা দিন',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPartnerIntroView({
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
  }) {
    final benefits = const [
      (
        icon: Icons.storefront_rounded,
        color: PartnerTheme.primaryBlue,
        title: 'অনলাইন মার্কেটপ্লেসে সারা দেশে বিক্রি',
        desc: 'আপনার দোকানের পণ্য সরাসরি প্রিয়ডিল অনলাইন মার্কেটপ্লেসে প্রদর্শন ও বিক্রির সুযোগ।',
      ),
      (
        icon: Icons.verified_rounded,
        color: PartnerTheme.primaryEmerald,
        title: 'ভেরিফায়েড পার্টনার ব্যাজ ও অগ্রাধিকার',
        desc: 'ভেরিফায়েড পার্টনার হিসেবে ক্রেতাদের সর্বোচ্চ আস্থা ও হোম পেজে বিশেষ প্রাধান্য।',
      ),
      (
        icon: Icons.account_balance_wallet_rounded,
        color: Color(0xFF4F46E5),
        title: 'দ্রুত ও নিরাপদ পে-আউট সিস্টেম',
        desc: 'বিকাশ, নগদ বা ব্যাংক অ্যাকাউন্টে সরাসরি এবং স্বচ্ছভাবে বিক্রির টাকা উত্তোলন।',
      ),
      (
        icon: Icons.campaign_rounded,
        color: Color(0xFFEA580C),
        title: 'ফ্রি ক্যাম্পেইন প্রমোশন ও রেফারেল আয়',
        desc: 'প্রিয়ডিলের বিশেষ অফার ক্যাম্পেইনে অংশগ্রহণ ও রেফারেল থেকে অতিরিক্ত আয়ের সুবিধা।',
      ),
    ];

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'প্রিয়ডিল পার্টনার প্রোগ্রাম',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'প্রিয়ডিল পার্টনার হয়ে আপনার ব্যবসাকে নিয়ে যান অনলাইনে!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'আপনার দোকানের তথ্য দিয়ে সহজেই প্রিয়ডিল ভেরিফায়েড পার্টনার হিসেবে নিবন্ধন করুন এবং অনলাইন বিক্রি, দ্রুত পে-আউট ও বিশেষ ব্যবসায়িক সুবিধা উপভোগ করুন।',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'পার্টনার হলে যেসব সুবিধা পাবেন',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ...benefits.map(
            (b) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: b.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(b.icon, size: 20, color: b.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          b.desc,
                          style: TextStyle(
                            fontSize: 12,
                            color: mutedCol,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () => setState(() => _showForm = true),
            icon: const Icon(Icons.handshake_rounded, size: 20),
            label: const Text(
              'পার্টনার হওয়ার জন্য আবেদন করুন',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: PartnerTheme.primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusView({
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
  }) {
    final app = _submittedApp!;
    final status = (app['status'] ?? 'pending').toString().toLowerCase();
    final isApproved = status == 'approved' || status == 'active';
    final statusColor =
        isApproved ? PartnerTheme.primaryEmerald : const Color(0xFFD97706);
    final statusTitle = isApproved
        ? 'আপনার পার্টনার আবেদন অনুমোদিত হয়েছে!'
        : 'আপনার পার্টনার আবেদন পেন্ডিং আছে';
    final statusSubtitle = isApproved
        ? 'আপনার প্রতিষ্ঠানটি প্রিয়ডিল পার্টনার হিসেবে নিবন্ধিত হয়েছে।'
        : 'আপনার আবেদনটি যাচাই-বাছাইয়ের জন্য অপেক্ষমাণ আছে। একবার আবেদন করার পর পুনরায় আবেদন করা যাবে না।';

    Widget infoRow(String label, String val) {
      if (val.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: mutedCol,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Text(
                val,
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

    final location = [
      (app['upazila'] ?? '').toString(),
      (app['district'] ?? '').toString(),
      (app['division'] ?? '').toString(),
    ].where((e) => e.isNotEmpty).join(', ');

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: statusColor.withValues(alpha: 0.35)),
            ),
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isApproved
                        ? Icons.verified_rounded
                        : Icons.hourglass_top_rounded,
                    color: statusColor,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isApproved ? 'অনুমোদিত (Approved)' : 'পেন্ডিং (Pending)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  statusTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  statusSubtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: mutedCol, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'জমা দেওয়া আবেদনের তথ্য',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const Divider(height: 18),
                infoRow('ব্যবসার নাম:', (app['business_name'] ?? '').toString()),
                infoRow('ব্যবসার ধরন:', (app['business_type'] ?? '').toString()),
                infoRow('মালিকের নাম:', (app['owner_name'] ?? '').toString()),
                infoRow('ফোন নম্বর:', (app['phone_1'] ?? '').toString()),
                infoRow('ইমেইল:', (app['email'] ?? '').toString()),
                infoRow('এলাকা:', location),
                infoRow('ঠিকানা:', (app['address'] ?? '').toString()),
                infoRow('ব্যাংক অ্যাকাউন্ট:', (app['bank_account'] ?? '').toString()),
                infoRow('মার্চেন্ট নম্বর:', (app['merchant_number'] ?? '').toString()),
                infoRow('ট্রেড লাইসেন্স নং:', (app['trade_license_no'] ?? '').toString()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
