import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../main.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import 'auth_screens.dart';
import '../theme/app_theme.dart';
import '../widgets/business_category_dropdown.dart';
import 'category_management_screen.dart';
import 'invoice_settings_screen.dart';
import 'outlet_management_screen.dart';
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
  String? _ownerPhotoPath; // session only, not persisted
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
    if (!mounted) return;
    setState(() {
      _account = acc;
      _profileLoading = false;
      _profileError = acc == null
          ? 'প্রোফাইল লোড হয়নি / Profile load failed'
          : null;
    });
  }

  Future<void> _editProfile() async {
    final acc = _account;
    if (acc == null) return;
    final bn = authLanguageNotifier.value == AppLanguage.bn;
    final nameCtrl = TextEditingController(text: acc.name);
    final phoneCtrl = TextEditingController(text: acc.phone);
    final emailCtrl = TextEditingController(text: acc.email);
    final shopCtrl = TextEditingController(text: acc.shopName);
    final addrCtrl = TextEditingController(text: acc.address);
    int? selectedCategoryId = acc.businessCategoryId;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            bn ? 'প্রোফাইল এডিট' : 'Edit profile',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: bn ? 'পুরো নাম' : 'Full name',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: bn ? 'মোবাইল নম্বর' : 'Mobile number',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: bn ? 'ইমেইল' : 'Email',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (!acc.isPersonal) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: shopCtrl,
                  decoration: InputDecoration(
                    labelText: bn ? 'দোকানের নাম' : 'Shop name',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  decoration: InputDecoration(
                    labelText: bn ? 'ঠিকানা' : 'Address',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (!acc.isPersonal) ...[
                const SizedBox(height: 10),
                BusinessCategoryDropdown(
                  bn: bn,
                  selectedId: selectedCategoryId,
                  required: false,
                  onChanged: (value) =>
                      setDialogState(() => selectedCategoryId = value),
                ),
              ],
              ],
            ),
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
    if (saved != true || !mounted) return;
    try {
      final fresh = await AuthService.updateProfile(
        name: nameCtrl.text,
        phone: phoneCtrl.text,
        email: emailCtrl.text,
        shopName: shopCtrl.text,
        address: addrCtrl.text,
        businessCategoryId: selectedCategoryId,
      );
      if (!mounted) return;
      setState(() => _account = fresh);
      await PartnerFinanceService.refresh();
      ApiService.showNotice(bn ? 'প্রোফাইল আপডেট হয়েছে' : 'Profile updated');
    } catch (e) {
      ApiService.showNotice(e.toString());
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 800,
      );
      if (picked != null && mounted) {
        setState(() => _ownerPhotoPath = picked.path);
        // No photo-upload endpoint in the API contract: be honest
        // that this preview is session-only, not saved on server.
        ApiService.showNotice(
          authLanguageNotifier.value == AppLanguage.bn
              ? 'ছবি আপলোডের API এখনো আসেনি — এই সেশনে শুধু প্রিভিউ দেখাবে, সার্ভারে সেভ হয়নি'
              : 'Photo upload API pending — preview only this session, not saved on server',
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('ছবি নেওয়া যায়নি')));
      }
    }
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
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
                            child: _ownerPhotoPath != null
                                ? Image.file(
                                    File(_ownerPhotoPath!),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Image.asset(
                                        'assets/images/app_logo.png',
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  )
                                : Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Image.asset(
                                      'assets/images/app_logo.png',
                                      fit: BoxFit.contain,
                                    ),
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
                              fontWeight: FontWeight.w900,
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
                    bn
                        ? 'ক্যাটাগরি ম্যানেজমেন্ট (আয় ও ব্যয়)'
                        : 'Category management (income & expense)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    bn
                        ? 'আয় ও ব্যয়ের ক্যাটাগরি চালু, বন্ধ ও নতুন যুক্ত'
                        : 'Enable, disable and add income/expense categories',
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CategoryManagementScreen(),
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
                const Divider(height: 1),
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
            child: ValueListenableBuilder<AppLanguage>(
              valueListenable: authLanguageNotifier,
              builder: (context, language, _) {
                final s = AuthStrings(language);
                return Column(
                  children: [
                    ListTile(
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
                    ),
                    const Divider(height: 1),
                    ListTile(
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
                    ),
                  ],
                );
              },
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
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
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
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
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
                    fontWeight: FontWeight.w800,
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
        ],
      ),
    );
  }
}
