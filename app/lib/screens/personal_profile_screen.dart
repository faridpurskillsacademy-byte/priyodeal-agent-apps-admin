import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/photo_crop_dialog.dart';
import 'personal_services_screens.dart';

/// Full-screen Personal Profile page matching the clean icon-left card design.
/// Opens in view mode with "প্রোফাইল এডিট করুন"; tapping switches to edit mode
/// and persists updates locally + via [AuthService.updateProfile].
class PersonalProfileScreen extends StatefulWidget {
  final AuthAccount account;
  final String? initialPhotoPath;

  const PersonalProfileScreen({
    super.key,
    required this.account,
    this.initialPhotoPath,
  });

  @override
  State<PersonalProfileScreen> createState() => _PersonalProfileScreenState();
}

class _PersonalProfileScreenState extends State<PersonalProfileScreen> {
  static const String _extraKey = 'personal_profile_extra_v1';
  static const String _photoKey = 'profile_owner_photo_path_v1';
  static const Color _brandBlue = Color(0xFF0D52C4);

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _detailAddrCtrl;
  final TextEditingController _pinCtrl = TextEditingController();

  String? _division;
  String? _district;
  String? _upazila;
  String? _photoPath;
  Uint8List? _photoBytes;

  bool _isEditing = false;
  bool _saving = false;
  bool _obscurePin = true;

  @override
  void initState() {
    super.initState();
    final acc = widget.account;
    _nameCtrl = TextEditingController(text: acc.name);
    _phoneCtrl = TextEditingController(text: acc.phone);
    _emailCtrl = TextEditingController(text: acc.email);
    _detailAddrCtrl = TextEditingController(text: acc.address);
    _photoPath = widget.initialPhotoPath;

    _nameCtrl.addListener(_onFieldChanged);
    _phoneCtrl.addListener(_onFieldChanged);
    _emailCtrl.addListener(_onFieldChanged);
    _detailAddrCtrl.addListener(_onFieldChanged);
    _pinCtrl.addListener(_onFieldChanged);

    _loadSavedDetails();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSavedDetails() async {
    try {
      final loadedBytes = await ProfilePhotoStore.load();
      if (loadedBytes != null) _photoBytes = loadedBytes;
      final prefs = await SharedPreferences.getInstance();
      if (_photoPath == null || _photoPath!.isEmpty) {
        final savedPhoto = prefs.getString(_photoKey);
        if (savedPhoto != null &&
            savedPhoto.isNotEmpty &&
            File(savedPhoto).existsSync()) {
          _photoPath = savedPhoto;
        }
      }
      final raw = prefs.getString(_extraKey);
      if (raw != null && raw.isNotEmpty) {
        final d = jsonDecode(raw);
        if (d is Map) {
          final savedName = d['name']?.toString().trim() ?? '';
          final savedPhone = d['phone1']?.toString().trim() ?? '';
          final savedEmail = d['email']?.toString().trim() ?? '';
          final savedDetail = d['detailAddress']?.toString().trim() ?? '';
          final savedPin = d['securityPin']?.toString().trim() ?? '';
          if (savedName.isNotEmpty) _nameCtrl.text = savedName;
          if (savedPhone.isNotEmpty) _phoneCtrl.text = savedPhone;
          if (savedEmail.isNotEmpty) _emailCtrl.text = savedEmail;
          if (savedDetail.isNotEmpty) _detailAddrCtrl.text = savedDetail;
          if (savedPin.isNotEmpty) _pinCtrl.text = savedPin;

          final div = d['division']?.toString() ?? '';
          final dist = d['district']?.toString() ?? '';
          final upz = d['thana']?.toString() ?? '';
          if (div.isNotEmpty &&
              div != 'সব বিভাগ' &&
              AppLocationStore.bdLocations.containsKey(div)) {
            _division = div;
            final dists = AppLocationStore.bdLocations[div]!;
            if (dist.isNotEmpty &&
                dist != 'সব জেলা' &&
                dists.containsKey(dist)) {
              _district = dist;
              final upzs = dists[dist] ?? const <String>[];
              if (upz.isNotEmpty &&
                  upz != 'সব উপজেলা' &&
                  upzs.contains(upz)) {
                _upazila = upz;
              }
            }
          }
        }
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _detailAddrCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  int get _completionPercent {
    int score = 0;
    if (_nameCtrl.text.trim().isNotEmpty) score += 15;
    if (_phoneCtrl.text.trim().isNotEmpty) score += 15;
    if (_hasPhoto) score += 15;
    if (_emailCtrl.text.trim().isNotEmpty) score += 10;
    if (_division != null && _division!.isNotEmpty) score += 10;
    if (_district != null && _district!.isNotEmpty) score += 10;
    if (_upazila != null && _upazila!.isNotEmpty) score += 10;
    if (_detailAddrCtrl.text.trim().isNotEmpty) score += 5;
    if (_pinCtrl.text.trim().length == 6) score += 10;
    return score.clamp(0, 100);
  }

  bool get _hasPhoto =>
      _photoBytes != null ||
      (_photoPath != null &&
          _photoPath!.isNotEmpty &&
          File(_photoPath!).existsSync());

  Color get _progressColor {
    final pct = _completionPercent;
    if (pct >= 80) return PartnerTheme.primaryEmerald;
    if (pct >= 50) return const Color(0xFFEA580C);
    return const Color(0xFFDC2626);
  }

  List<String> get _divisions => AppLocationStore.bdLocations.keys
      .where((d) => d != 'সব বিভাগ')
      .toList();

  List<String> get _districts {
    if (_division == null) return const [];
    final m = AppLocationStore.bdLocations[_division!];
    if (m == null) return const [];
    return m.keys.where((d) => d != 'সব জেলা').toList();
  }

  List<String> get _upazilas {
    if (_division == null || _district == null) return const [];
    final m = AppLocationStore.bdLocations[_division!];
    final list = m?[_district!];
    if (list == null) return const [];
    return list.where((u) => u != 'সব উপজেলা').toList();
  }

  Future<void> _pickPhoto() async {
    if (!_isEditing) {
      setState(() => _isEditing = true);
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'প্রোফাইল ছবি যুক্ত করুন',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(ctx, ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: const Text('ছবি তুলুন'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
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
                        padding: const EdgeInsets.symmetric(vertical: 13),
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
    if (source == null || !mounted) return;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 65,
        maxWidth: 640,
      );
      if (picked != null && mounted) {
        final rawBytes = await picked.readAsBytes();
        if (!mounted) return;
        final cropped = await showPhotoCropPositionDialog(
          context,
          sourcePath: picked.path,
          initialBytes: rawBytes,
          title: 'প্রোফাইল ছবি ক্রপ ও পজিশন করুন',
        );
        if (cropped == null || !mounted) return;
        setState(() {
          _photoPath = cropped.path;
          _photoBytes = cropped.bytes;
        });
      }
    } catch (e) {
      if (mounted) {
        ApiService.showNotice('ছবি নেওয়া যায়নি: $e');
      }
    }
  }

  Future<void> _pickOptionSheet({
    required String title,
    required List<String> options,
    required String? current,
    required ValueChanged<String> onSelected,
  }) async {
    if (!_isEditing) return;
    if (options.isEmpty) {
      ApiService.showNotice('আগে উপরের অপশনটি নির্বাচন করুন');
      return;
    }
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final filtered = query.isEmpty
                ? options
                : options.where((o) => o.contains(query)).toList();
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.65,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                      child: Row(
                        children: [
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
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        onChanged: (v) => setSheet(() => query = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'খুঁজুন...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 19),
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
                    const SizedBox(height: 8),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final item = filtered[i];
                          final selected = item == current;
                          return ListTile(
                            dense: true,
                            title: Text(
                              item,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? _brandBlue : null,
                              ),
                            ),
                            trailing: selected
                                ? const Icon(Icons.check_circle_rounded,
                                    color: _brandBlue, size: 20)
                                : null,
                            onTap: () => Navigator.pop(ctx, item),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (picked != null && mounted) {
      onSelected(picked);
    }
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final pin = _pinCtrl.text.trim();
    if (pin.isNotEmpty && pin.length != 6) {
      ApiService.showNotice('নিরাপত্তা পিন অবশ্যই ৬ সংখ্যার হতে হবে');
      return;
    }
    setState(() => _saving = true);
    AuthAccount? updatedAccount;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _extraKey,
        jsonEncode({
          'name': _nameCtrl.text.trim(),
          'phone1': _phoneCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'division': _division ?? 'সব বিভাগ',
          'district': _district ?? 'সব জেলা',
          'thana': _upazila ?? 'সব উপজেলা',
          'detailAddress': _detailAddrCtrl.text.trim(),
          'securityPin': pin,
        }),
      );
      if (_photoPath != null && _photoPath!.isNotEmpty) {
        await prefs.setString(_photoKey, _photoPath!);
      }
      if (_division != null && _division!.isNotEmpty) {
        await AppLocationStore.save(
          _division!,
          _district ?? 'সব জেলা',
          _upazila ?? 'সব উপজেলা',
        );
      }

      final composedAddress = [
        if (_detailAddrCtrl.text.trim().isNotEmpty) _detailAddrCtrl.text.trim(),
        if (_upazila != null && _upazila!.isNotEmpty) _upazila!,
        if (_district != null && _district!.isNotEmpty) _district!,
        if (_division != null && _division!.isNotEmpty) _division!,
      ].join(', ');

      try {
        updatedAccount = await AuthService.updateProfile(
          name: _nameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          shopName: widget.account.shopName,
          address: composedAddress,
        );
      } catch (_) {
        // Offline or server unavailable — local save succeeded.
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    setState(() => _isEditing = false);
    ApiService.showNotice('ব্যক্তিগত প্রোফাইল সফলভাবে আপডেট হয়েছে!');
    Navigator.pop(context, {
      'account': updatedAccount,
      'photoPath': _photoPath,
    });
  }

  Widget _iconFieldRow({
    required IconData icon,
    required String label,
    bool requiredField = false,
    required Widget field,
    required bool isDark,
  }) {
    final iconBg = isDark
        ? _brandBlue.withValues(alpha: 0.18)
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
            child: Icon(icon, size: 19, color: _brandBlue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    text: label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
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
    final fill = isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F5F8);
    final borderCol =
        isDark ? const Color(0xFF334155) : const Color(0xFFD8E1EE);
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide:
            BorderSide(color: _isEditing ? borderCol : Colors.transparent),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide:
            BorderSide(color: _isEditing ? borderCol : Colors.transparent),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _brandBlue, width: 1.4),
      ),
    );
  }

  Widget _pickerBox({
    required String? value,
    required String hint,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final fill = isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F5F8);
    final borderCol =
        isDark ? const Color(0xFF334155) : const Color(0xFFD8E1EE);
    final hasValue = value != null && value.isNotEmpty;
    return InkWell(
      onTap: _isEditing ? onTap : null,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: _isEditing ? borderCol : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                hasValue ? value : hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: hasValue
                      ? (isDark ? Colors.white : const Color(0xFF1E293B))
                      : (isDark ? Colors.white38 : const Color(0xFF94A3B8)),
                  fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            if (_isEditing)
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: isDark ? Colors.white54 : const Color(0xFF64748B),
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
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final pct = _completionPercent;
    final initial = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim().substring(0, 1).toUpperCase()
        : 'P';

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor:
            isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FB),
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: 54,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: InkWell(
              onTap: () => Navigator.pop(context),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: borderCol),
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 19),
              ),
            ),
          ),
        ),
        titleSpacing: 6,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ব্যক্তিগত প্রোফাইল',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            Text(
              'আপনার ব্যক্তিগত তথ্য আপডেট করুন',
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.white60 : const Color(0xFF64748B),
                fontWeight: FontWeight.w500,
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
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top blue info banner
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: _brandBlue,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: _brandBlue.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        color: _brandBlue,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'আপনার ব্যক্তিগত পরিচয় দিন',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'সঠিক তথ্য দিন, যাতে আপনার অ্যাকাউন্ট আরও সুরক্ষিত হয়।',
                            style: TextStyle(
                              color: Color(0xFFE0ECFF),
                              fontSize: 11.2,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Main white card
              Container(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Avatar with circular progress ring
                    Center(
                      child: GestureDetector(
                        onTap: _pickPhoto,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 106,
                              height: 106,
                              child: CircularProgressIndicator(
                                value: pct / 100.0,
                                strokeWidth: 4.5,
                                backgroundColor: isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFE5E7EB),
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(_progressColor),
                              ),
                            ),
                            Container(
                              width: 90,
                              height: 90,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFEAECEF),
                                shape: BoxShape.circle,
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: _photoBytes != null
                                  ? Image.memory(
                                      _photoBytes!,
                                      fit: BoxFit.cover,
                                    )
                                  : (_photoPath != null &&
                                          _photoPath!.isNotEmpty &&
                                          File(_photoPath!).existsSync())
                                      ? Image.file(
                                          File(_photoPath!),
                                          fit: BoxFit.cover,
                                        )
                                      : Center(
                                          child: Text(
                                            initial,
                                            style: TextStyle(
                                              fontSize: 36,
                                              fontWeight: FontWeight.w800,
                                              color: isDark
                                                  ? Colors.white70
                                                  : const Color(0xFF64748B),
                                            ),
                                          ),
                                        ),
                            ),
                            if (_isEditing)
                              Positioned(
                                right: 2,
                                bottom: 2,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: _brandBlue,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '$pct% প্রোফাইল সম্পন্ন',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _progressColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'যেকোনো ছবি দিন, নিজে থেকে ৮০ KB-তে ছোট হবে',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? Colors.white54
                            : const Color(0xFF7B8794),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // পূর্ণ নাম *
                    _iconFieldRow(
                      icon: Icons.person_outline_rounded,
                      label: 'পূর্ণ নাম',
                      requiredField: true,
                      isDark: isDark,
                      field: TextFormField(
                        controller: _nameCtrl,
                        readOnly: !_isEditing,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _fieldDecoration(
                          hint: 'আপনার পূর্ণ নাম লিখুন',
                          isDark: isDark,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'পূর্ণ নাম লিখুন'
                            : null,
                      ),
                    ),

                    // মোবাইল নম্বর * (with ✓ ভেরিফায়েড badge)
                    _iconFieldRow(
                      icon: Icons.phone_android_rounded,
                      label: 'মোবাইল নম্বর',
                      requiredField: true,
                      isDark: isDark,
                      field: TextFormField(
                        controller: _phoneCtrl,
                        readOnly: !_isEditing,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(11),
                        ],
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _fieldDecoration(
                          hint: '01XXXXXXXXX',
                          isDark: isDark,
                          suffixIcon: Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: Color(0xFF16A34A),
                                  size: 16,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'ভেরিফায়েড',
                                  style: TextStyle(
                                    color: Color(0xFF16A34A),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        validator: (v) {
                          final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                          if (digits.length != 11) {
                            return '১১ সংখ্যার মোবাইল নম্বর দিন';
                          }
                          return null;
                        },
                      ),
                    ),

                    // ইমেইল
                    _iconFieldRow(
                      icon: Icons.mail_outline_rounded,
                      label: 'ইমেইল',
                      isDark: isDark,
                      field: TextFormField(
                        controller: _emailCtrl,
                        readOnly: !_isEditing,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: _fieldDecoration(
                          hint: 'example@mail.com',
                          isDark: isDark,
                        ),
                      ),
                    ),

                    const SizedBox(height: 6),
                    const Text(
                      'অবস্থান তথ্য',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: _brandBlue,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // বিভাগ * & জেলা * side-by-side
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _iconFieldRow(
                            icon: Icons.map_outlined,
                            label: 'বিভাগ',
                            requiredField: true,
                            isDark: isDark,
                            field: _pickerBox(
                              value: _division,
                              hint: 'অপশন নির্বাচন...',
                              isDark: isDark,
                              onTap: () => _pickOptionSheet(
                                title: 'বিভাগ নির্বাচন করুন',
                                options: _divisions,
                                current: _division,
                                onSelected: (v) => setState(() {
                                  _division = v;
                                  _district = null;
                                  _upazila = null;
                                }),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _iconFieldRow(
                            icon: Icons.apartment_rounded,
                            label: 'জেলা',
                            requiredField: true,
                            isDark: isDark,
                            field: _pickerBox(
                              value: _district,
                              hint: 'অপশন নির্বাচন...',
                              isDark: isDark,
                              onTap: () => _pickOptionSheet(
                                title: 'জেলা নির্বাচন করুন',
                                options: _districts,
                                current: _district,
                                onSelected: (v) => setState(() {
                                  _district = v;
                                  _upazila = null;
                                }),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // উপজেলা *
                    _iconFieldRow(
                      icon: Icons.explore_outlined,
                      label: 'উপজেলা',
                      requiredField: true,
                      isDark: isDark,
                      field: _pickerBox(
                        value: _upazila,
                        hint: 'অপশন নির্বাচন করুন',
                        isDark: isDark,
                        onTap: () => _pickOptionSheet(
                          title: 'উপজেলা নির্বাচন করুন',
                          options: _upazilas,
                          current: _upazila,
                          onSelected: (v) => setState(() => _upazila = v),
                        ),
                      ),
                    ),

                    // বিস্তারিত ঠিকানা
                    _iconFieldRow(
                      icon: Icons.location_on_outlined,
                      label: 'বিস্তারিত ঠিকানা',
                      isDark: isDark,
                      field: TextFormField(
                        controller: _detailAddrCtrl,
                        readOnly: !_isEditing,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: _fieldDecoration(
                          hint: 'ঠিকানা',
                          isDark: isDark,
                        ),
                      ),
                    ),

                    // নিরাপত্তা পিন *
                    _iconFieldRow(
                      icon: Icons.security_rounded,
                      label: 'নিরাপত্তা পিন',
                      requiredField: true,
                      isDark: isDark,
                      field: _isEditing
                          ? TextFormField(
                              controller: _pinCtrl,
                              obscureText: _obscurePin,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6),
                              ],
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 2,
                              ),
                              decoration: _fieldDecoration(
                                hint: '৬ সংখ্যার নিরাপত্তা পিন দিন',
                                isDark: isDark,
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePin
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePin = !_obscurePin,
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFF3F5F8),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Text(
                                _pinCtrl.text.trim().length == 6
                                    ? '•••••• (সেট করা আছে)'
                                    : 'সেট করা নেই',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _pinCtrl.text.trim().length == 6
                                      ? PartnerTheme.primaryEmerald
                                      : (isDark
                                          ? Colors.white70
                                          : const Color(0xFF334155)),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            border: Border(top: BorderSide(color: borderCol)),
          ),
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _saving
                  ? null
                  : () {
                      if (_isEditing) {
                        _saveProfile();
                      } else {
                        setState(() => _isEditing = true);
                      }
                    },
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      _isEditing ? Icons.check_rounded : Icons.edit_outlined,
                      size: 19,
                    ),
              label: Text(
                _isEditing ? 'প্রোফাইল সংরক্ষণ করুন' : 'প্রোফাইল এডিট করুন',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _brandBlue,
                foregroundColor: Colors.white,
                elevation: 0,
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
