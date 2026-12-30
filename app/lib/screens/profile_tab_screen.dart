import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import 'auth_screens.dart';
import '../theme/app_theme.dart';
import '../widgets/photo_crop_dialog.dart';
import 'business_profile_screen.dart';
import 'category_management_screen.dart';
import 'invoice_settings_screen.dart';
import 'outlet_management_screen.dart';
import 'reward_points_screen.dart';
import 'shop_qr_screen.dart';
import 'staff_login_screen.dart';
import 'partner_application_screen.dart';
import 'personal_profile_screen.dart';
import 'personal_services_screens.dart';
import 'policies_screen.dart';
import 'staff_roles_screen.dart';

class ProfileTabScreen extends StatefulWidget {
  final VoidCallback onSwitchOutlet;
  final VoidCallback onOpenQr;
  final VoidCallback onOpenStaffRoles;
  final VoidCallback onOpenAllModules;
  final VoidCallback onOpenNotes;
  final VoidCallback onOpenCashClose;

  const ProfileTabScreen({
    super.key,
    required this.onSwitchOutlet,
    required this.onOpenQr,
    required this.onOpenStaffRoles,
    required this.onOpenAllModules,
    required this.onOpenNotes,
    required this.onOpenCashClose,
  });

  @override
  State<ProfileTabScreen> createState() => _ProfileTabScreenState();
}

class _ProfileTabScreenState extends State<ProfileTabScreen> {
  String? _ownerPhotoPath;
  String? _shopPhotoPath;
  Uint8List? _shopPhotoBytes;
  AuthAccount? _account;
  bool _profileLoading = true;
  String? _profileError;

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    authLanguageNotifier.addListener(_onLanguageChanged);
    _loadProfile();
  }

  @override
  void dispose() {
    authLanguageNotifier.removeListener(_onLanguageChanged);
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final acc = await AuthService.currentAccount();
    await StaffSessionStore.loadSession();
    await ProfilePhotoStore.load(forceReload: true);
    String? savedOwner;
    String? savedShop;
    try {
      final prefs = await SharedPreferences.getInstance();
      final o = prefs.getString('profile_owner_photo_path_v1');
      if (o != null && o.isNotEmpty && File(o).existsSync()) {
        savedOwner = o;
      }
      final s = prefs.getString('profile_shop_banner_photo_v1');
      if (s != null && s.isNotEmpty && File(s).existsSync()) {
        savedShop = s;
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _account = acc;
      _ownerPhotoPath = savedOwner ?? _ownerPhotoPath;
      _shopPhotoPath = savedShop ?? _shopPhotoPath;
      _profileLoading = false;
      _profileError = acc == null
          ? 'প্রোফাইল লোড হয়নি / Profile load failed'
          : null;
    });
  }

  Future<void> _pickShopBannerPhoto(ImageSource source) async {
    try {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1280,
      );
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          _shopPhotoPath = picked.path;
          _shopPhotoBytes = bytes;
        });
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('profile_shop_banner_photo_v1', picked.path);
        } catch (_) {}
        ApiService.showNotice(
          authLanguageNotifier.value == AppLanguage.bn
              ? 'দোকানের ছবি আপডেট হয়েছে!'
              : 'Shop photo updated!',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('দোকানের ছবি নেওয়া যায়নি: $e'),
            backgroundColor: PartnerTheme.dangerRose,
          ),
        );
      }
    }
  }

  Widget _shopPhotoPlaceholder(bool bn) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0A3D7A), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.add_business_rounded,
            color: Colors.white70,
            size: 36,
          ),
          const SizedBox(height: 6),
          Text(
            bn ? 'আপনার দোকানের ছবি যুক্ত করুন' : 'Upload your shop photo',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showShopPhotoSheet() {
    final bn = authLanguageNotifier.value == AppLanguage.bn;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bn ? 'দোকানের ছবি যুক্ত / পরিবর্তন করুন' : 'Update shop photo',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: PartnerTheme.primaryBlue),
                title: Text(bn ? 'গ্যালারি থেকে ছবি নিন' : 'Choose from gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickShopBannerPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined,
                    color: PartnerTheme.primaryEmerald),
                title: Text(bn ? 'ক্যামেরা দিয়ে ছবি তুলুন' : 'Take photo with camera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickShopBannerPhoto(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editProfile() async {
    final acc = _account;
    if (acc == null) return;
    if (acc.isPersonal || AuthService.isPersonalAccount) {
      final res = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(
          builder: (_) => PersonalProfileScreen(
            account: acc,
            initialPhotoPath: _ownerPhotoPath,
          ),
        ),
      );
      if (res != null && mounted) {
        setState(() {
          if (res['account'] is AuthAccount) {
            _account = res['account'] as AuthAccount;
          }
          if (res['photoPath'] is String) {
            _ownerPhotoPath = res['photoPath'] as String;
          }
        });
      }
      return;
    }
    final res = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => BusinessProfileScreen(
          account: acc,
          initialPhotoPath: _ownerPhotoPath,
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        if (res['account'] is AuthAccount) {
          _account = res['account'] as AuthAccount;
        }
        if (res['photoPath'] is String) {
          _ownerPhotoPath = res['photoPath'] as String;
        }
      });
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 640,
        requestFullMetadata: false,
      );
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        final cropped = await showPhotoCropPositionDialog(
          context,
          sourcePath: picked.path,
          initialBytes: bytes,
          title: authLanguageNotifier.value == AppLanguage.bn
              ? 'প্রোফাইল ছবি ক্রপ ও পজিশন করুন'
              : 'Crop & position profile photo',
        );
        if (cropped != null && mounted) {
          setState(() => _ownerPhotoPath = cropped.path);
          ApiService.showNotice(
            authLanguageNotifier.value == AppLanguage.bn
                ? 'প্রোফাইল ছবি আপডেট করা হয়েছে!'
                : 'Profile photo updated!',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ছবি নেওয়া যায়নি: $e'),
            backgroundColor: PartnerTheme.dangerRose,
          ),
        );
      }
    }
  }

  Future<bool?> _showPhotoResizePreview(String path, {Uint8List? bytes}) {
    final bn = authLanguageNotifier.value == AppLanguage.bn;
    double scale = 1.0;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text(
            bn ? 'ছবির সাইজ ও পজিশন ঠিক করুন' : 'Adjust photo size & position',
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 220,
                  height: 220,
                  color: Colors.black12,
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 3.0,
                    child: Transform.scale(
                      scale: scale,
                      child: Image.file(File(path), fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.zoom_out_rounded, size: 18),
                  Expanded(
                    child: Slider(
                      value: scale,
                      min: 0.8,
                      max: 2.5,
                      onChanged: (v) => setDlg(() => scale = v),
                    ),
                  ),
                  const Icon(Icons.zoom_in_rounded, size: 18),
                ],
              ),
              Text(
                bn
                    ? 'ছবি টেনে বা জুম স্লাইডার দিয়ে পছন্দমতো সাইজ করুন'
                    : 'Drag or use zoom slider to adjust size',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(bn ? 'বাতিল' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(bn ? 'সংরক্ষণ করুন' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPhotoSheet() {
    final bn = authLanguageNotifier.value == AppLanguage.bn;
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
            Text(
              bn ? 'প্রোফাইল ছবি আপডেট করুন' : 'Update profile photo',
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
                    label: Text(bn ? 'ছবি তুলুন' : 'Take photo'),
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
                    label: Text(bn ? 'গ্যালারি' : 'Gallery'),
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

  Future<void> _confirmClearAllPersonalData(bool bn) async {
    final categories = <({String id, String titleBn, String titleEn, List<String> keys})>[
      (
        id: 'budget_savings',
        titleBn: 'বাজেট ও সঞ্চয়ের হিসাব',
        titleEn: 'Budgets & Savings',
        keys: const ['personal_budgets_v1', 'personal_savings_entries_v1'],
      ),
      (
        id: 'wallet',
        titleBn: 'ক্যাশব্যাক ওয়ালেট',
        titleEn: 'Cashback Wallet',
        keys: const ['personal_wallet_entries_v1'],
      ),
      (
        id: 'orders',
        titleBn: 'শপিং ও অর্ডার হিস্ট্রি',
        titleEn: 'Shopping & Orders',
        keys: const ['personal_shopping_orders_v1'],
      ),
      (
        id: 'doctor',
        titleBn: 'ডাক্তার সিরিয়াল বুকিং',
        titleEn: 'Doctor Serial Bookings',
        keys: const ['personal_doctor_bookings_v1'],
      ),
      (
        id: 'backup_settings',
        titleBn: 'লোকেশন, ব্যাকআপ ও সেটিংস',
        titleEn: 'Location, Backups & Settings',
        keys: const [
          'personal_shopping_location_v1',
          'personal_profile_extra_v1',
          'personal_hisab_tile_order_v1',
          'personal_last_backup_at',
          'personal_backup_snapshot_v1',
        ],
      ),
    ];

    final selected = <String>{};
    final confirmedIds = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final allSelected = selected.length == categories.length;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: PartnerTheme.dangerRose),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    bn ? 'কোন ডাটা মুছে ফেলবেন?' : 'Select data to delete',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: PartnerTheme.dangerRose,
                      title: Text(
                        bn ? 'সবগুলো (অল ডাটা)' : 'All Data (Select All)',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: PartnerTheme.dangerRose,
                        ),
                      ),
                      value: allSelected,
                      onChanged: (v) {
                        setDlgState(() {
                          if (v == true) {
                            selected.addAll(categories.map((c) => c.id));
                          } else {
                            selected.clear();
                          }
                        });
                      },
                    ),
                    const Divider(height: 8),
                    ...categories.map(
                      (c) => CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: PartnerTheme.dangerRose,
                        title: Text(
                          bn ? c.titleBn : c.titleEn,
                          style: const TextStyle(fontSize: 13),
                        ),
                        value: selected.contains(c.id),
                        onChanged: (v) {
                          setDlgState(() {
                            if (v == true) {
                              selected.add(c.id);
                            } else {
                              selected.remove(c.id);
                            }
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(bn ? 'বাতিল' : 'Cancel'),
              ),
              ElevatedButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, Set<String>.from(selected)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.dangerRose,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  allSelected
                      ? (bn ? 'সব মুছে ফেলুন' : 'Delete All')
                      : (bn ? 'নির্বাচিত মুছুন' : 'Delete Selected'),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (confirmedIds == null || confirmedIds.isEmpty || !mounted) return;

    // Final safety confirmation + PIN / Password check before erasing data
    final pinCtrl = TextEditingController();
    final pinVerified = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPinState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.lock_outline_rounded, color: PartnerTheme.dangerRose),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  bn ? 'নিশ্চিতকরণ ও পিন দিন' : 'Confirm with PIN / Password',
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
                bn
                    ? 'সতর্কতা: নির্বাচিত ${PartnerFinanceService.toBn(confirmedIds.length)}টি ক্যাটাগরির ডাটা স্থায়ীভাবে মুছে যাবে। নিশ্চিত করতে আপনার পিন বা পাসওয়ার্ড দিন।'
                    : 'Warning: Selected data will be permanently deleted. Enter your PIN or password to confirm.',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                onChanged: (_) => setPinState(() {}),
                decoration: InputDecoration(
                  labelText: bn ? 'পিন / পাসওয়ার্ড' : 'PIN / Password',
                  hintText: bn ? 'কমপক্ষে ৪ সংখ্যার পিন বা পাসওয়ার্ড' : 'At least 4 characters',
                  prefixIcon: const Icon(Icons.password_rounded, size: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(bn ? 'বাতিল' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: pinCtrl.text.trim().length >= 4
                  ? () => Navigator.pop(ctx, true)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: PartnerTheme.dangerRose,
                foregroundColor: Colors.white,
              ),
              child: Text(bn ? 'নিশ্চিত করে মুছুন' : 'Confirm Delete'),
            ),
          ],
        ),
      ),
    );
    pinCtrl.dispose();
    if (pinVerified != true) return;

    final prefs = await SharedPreferences.getInstance();
    for (final c in categories) {
      if (confirmedIds.contains(c.id)) {
        for (final k in c.keys) {
          await prefs.remove(k);
        }
      }
    }
    if (!mounted) return;
    final deletedAll = confirmedIds.length == categories.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deletedAll
              ? (bn
                  ? 'আপনার সকল ডাটা সফলভাবে মুছে ফেলা হয়েছে।'
                  : 'All selected data has been deleted.')
              : (bn
                  ? 'নির্বাচিত ${PartnerFinanceService.toBn(confirmedIds.length)}টি ক্যাটাগরির ডাটা মুছে ফেলা হয়েছে।'
                  : 'Deleted ${confirmedIds.length} selected categories.'),
        ),
        backgroundColor: PartnerTheme.dangerRose,
      ),
    );
  }

  Future<void> _openPersonalDataBackupSheet(bool bn) async {
    final prefs = await SharedPreferences.getInstance();
    final lastBackup = prefs.getString('personal_last_backup_at');
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.cloud_upload_outlined,
                    color: PartnerTheme.primaryBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bn ? 'ডাটা ব্যাকআপ' : 'Data Backup',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        lastBackup != null
                            ? (bn
                                ? 'সর্বশেষ ব্যাকআপ: $lastBackup'
                                : 'Last backup: $lastBackup')
                            : (bn
                                ? 'আপনার বাজেট, ওয়ালেট, অর্ডার ও হিসাব সুরক্ষিত রাখুন'
                                : 'Back up budgets, wallet, orders & ledger'),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                final now = DateTime.now();
                final stamp =
                    '${PartnerFinanceService.toBn(now.day)}/${PartnerFinanceService.toBn(now.month)}/${PartnerFinanceService.toBn(now.year)} ${PartnerFinanceService.toBn(now.hour)}:${PartnerFinanceService.toBn(now.minute).padLeft(2, '০')}';
                final payload = <String, dynamic>{
                  'app': 'PriyoDeal Personal',
                  'backup_at': now.toIso8601String(),
                  'account': _account?.name ?? '',
                  'phone': _account?.phone ?? '',
                  'budgets': prefs.getString('personal_budgets_v1'),
                  'wallet': prefs.getString('personal_wallet_entries_v1'),
                  'orders': prefs.getString('personal_shopping_orders_v1'),
                  'doctor_bookings':
                      prefs.getString('personal_doctor_bookings_v1'),
                  'subscription': prefs.getString('personal_subscription_v1'),
                  'location': prefs.getString('personal_shopping_location_v1'),
                  'profile_extra': prefs.getString('personal_profile_extra_v1'),
                };
                await prefs.setString('personal_last_backup_at', stamp);
                await prefs.setString(
                  'personal_backup_snapshot_v1',
                  jsonEncode(payload),
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      bn
                          ? 'আপনার সকল ব্যক্তিগত ডাটা সফলভাবে ব্যাকআপ হয়েছে ($stamp)!'
                          : 'Personal data backed up successfully ($stamp)!',
                    ),
                    backgroundColor: PartnerTheme.primaryEmerald,
                  ),
                );
              },
              icon: const Icon(Icons.backup_rounded, size: 18),
              label: Text(
                bn ? 'এখনই ডাটা ব্যাকআপ করুন' : 'Back Up Now',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final snap = prefs.getString('personal_backup_snapshot_v1') ??
                    jsonEncode({'app': 'PriyoDeal Personal', 'empty': true});
                await SharePlus.instance.share(
                  ShareParams(
                    text: snap,
                    subject: 'PriyoDeal Personal Data Backup',
                  ),
                );
              },
              icon: const Icon(Icons.share_rounded, size: 18),
              label: Text(
                bn ? 'ব্যাকআপ ফাইল শেয়ার / সংরক্ষণ করুন' : 'Share / Export Backup',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _uniqueReferralCode() {
    final acc = _account;
    final parsedId = int.tryParse((acc?.id ?? '').trim());
    final seq = (parsedId != null && parsedId > 0) ? parsedId : 1;
    final digits = seq.toString().padLeft(4, '0');
    final isPersonal = acc?.isPersonal ?? false;
    return isPersonal ? 'PD$digits' : 'PDM$digits';
  }

  void _openReferralSheet(bool bn, {bool isBusiness = false}) {
    final code = _uniqueReferralCode();
    final link = 'https://priyodeal.com/register?ref=$code';
    final shareMsg = bn
        ? 'প্রিয়ডিল অ্যাপে অ্যাকাউন্ট খুলুন আমার রেফারেল কোড ব্যবহার করে!\nরেফারেল কোড: $code\nলিংক: $link\nপ্রতিটি কাস্টমার রেফারে ১০ রিওয়ার্ড পয়েন্ট, ব্যবসায়িক রিসেলার রেফারে ২০ রিওয়ার্ড পয়েন্ট এবং প্রতিটি কেনাকাটায় বিশেষ রেফারেল কমিশন পান!'
        : 'Join PriyoDeal using my referral code!\nReferral Code: $code\nLink: $link\nEarn 10 reward points per customer referral, 20 points per reseller, plus referral commissions!';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.card_giftcard_rounded,
                    color: PartnerTheme.primaryBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bn ? 'রেফারেল লিংক' : 'Referral Link',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        isBusiness
                            ? (bn
                                ? 'আপনার অ্যাকাউন্টের ইউনিক রেফারেল লিংক কপি ও শেয়ার করুন'
                                : 'Copy & share your unique account referral link')
                            : (bn
                                ? 'বন্ধুদের আমন্ত্রণ জানান এবং কেনাকাটায় কমিশন পান'
                                : 'Invite friends & earn commission on their purchases'),
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PartnerTheme.primaryBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: PartnerTheme.primaryBlue.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    bn ? 'আপনার ইউনিক রেফারেল কোড' : 'Your Unique Referral Code',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    code,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.5,
                      color: PartnerTheme.primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    link,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PartnerTheme.primaryEmerald.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: PartnerTheme.primaryEmerald.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                bn
                    ? 'আপনার এই রেফারেল লিংক ও কোড দিয়ে কেউ নতুন অ্যাকাউন্ট খুললে:\n• প্রতিটি কাস্টমার রেফারে পাবেন ১০ রিওয়ার্ড পয়েন্ট\n• প্রতিটি ব্যবসায়িক রিসেলার রেফারে পাবেন ২০ রিওয়ার্ড পয়েন্ট\n• পাশাপাশি প্রতিটি কেনাকাটায় পাবেন আকর্ষণীয় রেফারেল কমিশন!'
                    : 'Benefits when someone joins with your referral link:\n• 10 reward points per customer referral\n• 20 reward points per business reseller referral\n• Plus referral commission on every purchase!',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  color: PartnerTheme.darkEmerald,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: link));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            bn
                                ? 'রেফারেল কোড ও লিংক কপি হয়েছে ($code)'
                                : 'Referral link copied ($code)',
                          ),
                          backgroundColor: PartnerTheme.primaryBlue,
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: Text(
                      bn ? 'লিংক কপি' : 'Copy Link',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(
                        text: shareMsg,
                        subject: bn ? 'প্রিয়ডিল রেফারেল কোড ($code)' : 'PriyoDeal Referral ($code)',
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 17),
                    label: Text(
                      bn ? 'শেয়ার করুন' : 'Share',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (!isBusiness) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PersonalTeamManagementScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.groups_3_rounded, size: 17),
                      label: Text(
                        bn ? 'টিম ড্যাশবোর্ড' : 'Team Dashboard',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PersonalWalletReportScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.account_balance_wallet_rounded, size: 17),
                      label: Text(
                        bn ? 'কমিশন ওয়ালেট' : 'Commission Wallet',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bn = authLanguageNotifier.value == AppLanguage.bn;
    final personal = _account?.isPersonal ?? AuthService.isPersonalAccount;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Brand Shop Profile Card with Updatable Owner Photo
          Card(
            child: InkWell(
              onTap: _editProfile,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: _showPhotoSheet,
                      child: Stack(
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFFE6EBF4),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ValueListenableBuilder<Uint8List?>(
                              valueListenable: ProfilePhotoStore.bytesNotifier,
                              builder: (_, liveBytes, _) {
                                final bytes =
                                    liveBytes ?? ProfilePhotoStore.cachedBytes;
                                if (bytes != null) {
                                  return Image.memory(
                                    bytes,
                                    fit: BoxFit.cover,
                                  );
                                }
                                if (_ownerPhotoPath != null &&
                                    File(_ownerPhotoPath!).existsSync()) {
                                  return Image.file(
                                    File(_ownerPhotoPath!),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Image.asset(
                                        'assets/images/app_logo.png',
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  );
                                }
                                return Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Image.asset(
                                    'assets/images/app_logo.png',
                                    fit: BoxFit.contain,
                                  ),
                                );
                              },
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: PartnerTheme.primaryBlue,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _profileLoading
                                ? '...'
                                : (personal
                                      ? (_account?.name ?? '')
                                : (_account?.shopName.isNotEmpty == true
                                      ? _account!.shopName
                                            : PartnerFinanceService
                                                  .activeOutletName)),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _profileError ??
                                '${_account?.name ?? ''} • ${_account?.phone ?? ''}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: PartnerTheme.primaryEmerald.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              personal
                                  ? (bn
                                        ? 'ব্যক্তিগত অ্যাকাউন্ট'
                                        : 'Personal account')
                                  : (bn
                                  ? 'PriyoDeal Partner ERP (সম্পূর্ণ ফ্রি)'
                                        : 'PriyoDeal Partner ERP (Completely free)'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                          ),
                          ValueListenableBuilder<AppLanguage>(
                            valueListenable: authLanguageNotifier,
                            builder: (context, language, _) {
                              final bn = language == AppLanguage.bn;
                              final categoryName =
                                  _account?.businessCategoryName(bn: bn) ?? '';
                              if (categoryName.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Text(
                                  '${bn ? 'ব্যবসার ক্যাটাগরি' : 'Business category'}: $categoryName',
                                  key: const ValueKey(
                                    'profile-business-category',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryBlue,
                                  ),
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
            ),
          ),
          const SizedBox(height: 12),

          // Language Switcher Card (Top)
          Card(
            child: ValueListenableBuilder<AppLanguage>(
              valueListenable: authLanguageNotifier,
              builder: (context, language, _) {
                return ListTile(
                  leading: const Icon(
                    Icons.language_rounded,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    language == AppLanguage.bn
                        ? 'ভাষা / Language'
                        : 'Language / ভাষা',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: const LanguageSwitcher(),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    isDark ? Icons.nightlight_round : Icons.wb_sunny_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn ? 'ডার্ক থিম মোড' : 'Dark theme mode',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    isDark
                        ? (bn ? 'বর্তমানে ডার্ক থিম চালু' : 'Dark theme is on')
                        : (bn
                              ? 'বর্তমানে ক্লিন লাইট থিম চালু'
                              : 'Clean light theme is on'),
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: isDark,
                  onChanged: (v) => themeNotifier.value = v
                      ? ThemeMode.dark
                      : ThemeMode.light,
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.storefront_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn ? 'শাখা ও আউটলেট পরিবর্তন' : 'Branch & outlet',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                  ),
                  subtitle: Text(
                    PartnerFinanceService.activeOutletName,
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const OutletManagementScreen(),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.category_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn ? 'ক্যাটাগরি ম্যানেজ' : 'Category manage',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'পণ্য, সাপ্লায়ার, খরচ ও আয়ের ক্যাটাগরি পরিচালনা'
                        : 'Manage product, supplier, expense & income categories',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CategoryManagementScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFFEA580C),
                  ),
                  title: Text(
                    bn ? 'সাবস্ক্রিপশন প্যাকেজ' : 'Subscription plans',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    personal
                        ? (bn
                            ? 'মাসিক ও বাৎসরিক প্যাকেজ • ওয়ালেট উত্তোলনের জন্য'
                            : 'Monthly & yearly plans for wallet withdrawal')
                        : (bn
                            ? 'মাসিক ও বাৎসরিক ব্যবসায়িক সাবস্ক্রিপশন প্যাকেজ'
                            : 'Monthly & yearly business subscription plans'),
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PersonalSubscriptionScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.link_rounded,
                    color: PartnerTheme.primaryEmerald,
                  ),
                  title: Text(
                    bn ? 'রেফারেল লিংক' : 'Referral Link',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'কোড: ${_uniqueReferralCode()} • রেফারেল লিংক ও সুবিধাসমূহ দেখুন'
                        : 'Code: ${_uniqueReferralCode()} • View referral link & benefits',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openReferralSheet(bn, isBusiness: true),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.stars_rounded,
                    color: Color(0xFFD97706),
                  ),
                  title: Text(
                    bn ? 'রিওয়ার্ড পয়েন্ট' : 'Reward Points',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'কাস্টমার রেফারে ১০ পয়েন্ট • রিসেলার রেফারে ২০ পয়েন্ট'
                        : '10 pts per customer referral • 20 pts per reseller',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RewardPointsScreen(),
                    ),
                  ),
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.qr_code_2_rounded,
                    color: PartnerTheme.primaryIndigo,
                  ),
                  title: Text(
                    bn ? 'দোকানের কিউআর কোড' : 'Shop QR Code',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'গ্রাহক স্ক্যান করে আপনার দোকানের সকল পণ্য দেখতে পারবে'
                        : 'Customers scan to view all your shop products',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ShopQrCodeScreen(),
                    ),
                  ),
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.handshake_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn ? 'পার্টনার আবেদন' : 'Partner application',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'ব্যবসায়িক তথ্য দিয়ে পার্টনার হিসেবে আবেদন করুন'
                        : 'Apply as a partner with your business profile',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PartnerApplicationScreen(),
                    ),
                  ),
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.receipt_long_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn
                        ? 'ইনভয়েস ও ভাউচার সেটিংস'
                        : 'Invoice & voucher settings',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                  ),
                  subtitle: Text(
                    bn
                        ? 'ক্রয় ও বিক্রয়ের ভাউচার অটো কাস্টমাইজ করুন'
                        : 'Customize purchase & sales vouchers',
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const InvoiceSettingsScreen(),
                    ),
                  ),
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.qr_code_2_rounded,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn
                        ? 'প্রিয়ডিল পেমেন্ট QR স্ট্যান্ডি'
                        : 'PriyoDeal payment QR stand',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                  ),
                  subtitle: Text(
                    bn
                        ? 'দোকানের কাউন্টারে প্রিন্ট ও পেমেন্ট গ্রহণ'
                        : 'Print for shop counter & receive payment',
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenQr,
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.manage_accounts_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn
                        ? 'কর্মচারী ও রোল অ্যাক্সেস (ERP)'
                        : 'Staff & role access (ERP)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                  ),
                  subtitle: const Text(
                    'Owner, Manager, Salesman, Store Keeper',
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const StaffRolesScreen(),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.calculate_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn ? 'ক্যাশ মিলাই (দৈনিক ক্লোজিং)' : 'Cash closing (daily)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'হাতের ক্যাশ ও মালিকের উত্তোলন সমন্বয়'
                        : 'Reconcile cash in hand & owner drawings',
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenCashClose,
                ),
                if (!personal) const Divider(height: 1),
                if (!personal)
                ListTile(
                  leading: const Icon(
                    Icons.checklist_rounded,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn
                        ? 'ব্যবসার নোট ও রিমাইন্ডার'
                        : 'Business notes & reminders',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                  ),
                  subtitle: Text(
                    bn
                        ? 'বাজারের তালিকা ও কাজের রিমাইন্ডার'
                        : 'Shopping list & task reminders',
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenNotes,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.policy_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn ? 'নীতিমালা' : 'Policies',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'গোপনীয়তা, শর্তাবলি, রিটার্ন, ডেলিভারি, মার্চেন্ট ও রেফারেল নীতিমালা'
                        : 'Privacy, Terms, Return, Delivery, Merchant & Referral policies',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PoliciesScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.apps_rounded,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    personal
                        ? (bn ? 'সব মডিউল' : 'All modules')
                        : (bn
                        ? 'সব ERP মডিউল (১৮+ ফিচার)'
                              : 'All ERP modules (18+ features)'),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    personal
                        ? (bn
                              ? 'হিসাব, ক্যাশ বই ও রিপোর্ট'
                              : 'Accounts, cash book & reports')
                        : (bn
                        ? 'শাখা ট্রান্সফার, ভ্যাট ও অন্যান্য টুলস'
                              : 'Branch transfer, VAT & other tools'),
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenAllModules,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.android_rounded,
                      color: PartnerTheme.primaryBlue,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Md. Moshiur Rahman',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Android Developer',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryEmerald.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.language_rounded,
                      color: PartnerTheme.primaryEmerald,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Rabby Islam',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Web Developer • PriyoDeal Partner ERP v1.0.0',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          if (PartnerFinanceService.supportWhatsapp.isNotEmpty ||
              PartnerFinanceService.supportEmail.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryEmerald.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.support_agent_rounded,
                    color: PartnerTheme.primaryEmerald,
                    size: 20,
                  ),
                ),
                title: Text(
                  bn ? 'সাপোর্ট যোগাযোগ' : 'Support contact',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  [
                    if (PartnerFinanceService.supportWhatsapp.isNotEmpty)
                      'WhatsApp: ${PartnerFinanceService.supportWhatsapp}',
                    if (PartnerFinanceService.supportEmail.isNotEmpty)
                      PartnerFinanceService.supportEmail,
                  ].join(' • '),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.cloud_upload_outlined,
                    color: PartnerTheme.primaryBlue,
                  ),
                  title: Text(
                    bn ? 'ডাটা ব্যাকআপ' : 'Data backup',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    personal
                        ? (bn
                            ? 'আপনার ব্যক্তিগত হিসাব, বাজেট ও ওয়ালেট ব্যাকআপ রাখুন'
                            : 'Back up your personal ledger, budget & wallet')
                        : (bn
                            ? 'আপনার ব্যবসার সকল হিসাব, স্টক ও লেনদেন ব্যাকআপ রাখুন'
                            : 'Back up your business ledger, stock & transactions'),
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openPersonalDataBackupSheet(bn),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: PartnerTheme.dangerRose,
                  ),
                  title: Text(
                    bn ? 'সকল ডাটা মুছে ফেলুন' : 'Delete all data',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: PartnerTheme.dangerRose,
                    ),
                  ),
                  subtitle: Text(
                    personal
                        ? (bn
                            ? 'ব্যক্তিগত বাজেট, ওয়ালেট, অর্ডার ও সকল রেকর্ড রিসেট করুন'
                            : 'Reset budgets, wallet, orders & all local records')
                        : (bn
                            ? 'ব্যবসার সকল লোকাল ডাটা ও অর্ডার রেকর্ড রিসেট করুন'
                            : 'Reset all local business data & order records'),
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _confirmClearAllPersonalData(bn),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Logout Card (Very Bottom)
          Card(
            child: ValueListenableBuilder<AppLanguage>(
              valueListenable: authLanguageNotifier,
              builder: (context, language, _) {
                final s = AuthStrings(language);
                return ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: PartnerTheme.dangerRose,
                  ),
                  title: Text(
                    s.logout,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: PartnerTheme.dangerRose,
                    ),
                  ),
                  onTap: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(s.logoutConfirmTitle),
                        content: Text(s.logoutConfirmBody),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(s.cancel),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(s.logout),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !context.mounted) return;
                    await AuthService.logout();
                    PartnerFinanceService.clear();
                    if (!context.mounted) return;
                    Navigator.of(
                      context,
                      rootNavigator: true,
                    ).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) => const LoginScreen(),
                      ),
                      (_) => false,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
