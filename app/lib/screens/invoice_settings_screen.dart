import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

/// Persisted Invoice & Voucher Setup preferences matching the Live Preview Setup UI.
class InvoiceSettings {
  static bool showLogo = true;
  static bool showBusinessName = true;
  static bool showPhone1 = true;
  static bool showPhone2 = false;
  static bool showEmail = false;
  static bool showAddress = true;
  static bool showWebsite = false;
  static bool showCustomerInfo = true;
  static bool showDiscount = true;
  static bool showDeliveryCharge = true;
  static bool showPaymentSummary = true;
  static bool showSignature = false;
  static bool showFooterNote = true;

  static String shopPhone = '';
  static String shopPhone2 = '';
  static String shopEmail = '';
  static String shopAddress = '';
  static String shopWebsite = '';
  static String footerNote = 'ধন্যবাদ, আবার আসবেন!';
  static String defaultPaperSize = 'auto'; // 'auto' | 'a5' | 'a4'

  static bool get showShopContact =>
      showPhone1 || showPhone2 || showAddress || showEmail || showWebsite;
  static bool _loaded = false;

  static bool _boolOf(Map<String, dynamic> m, List<String> keys, bool fb) {
    for (final k in keys) {
      final v = m[k];
      if (v != null) return v == true || v == 1 || v == '1' || v == 'true';
    }
    return fb;
  }

  static void _apply(Map<String, dynamic> m) {
    if (m.isEmpty) return;
    showLogo = _boolOf(m, ['show_logo'], showLogo);
    showBusinessName = _boolOf(m, [
      'show_business_name',
      'show_shop_name',
    ], showBusinessName);
    showPhone1 = _boolOf(m, ['show_phone1', 'show_phone'], showPhone1);
    showPhone2 = _boolOf(m, ['show_phone2'], showPhone2);
    showEmail = _boolOf(m, ['show_email'], showEmail);
    showAddress = _boolOf(m, ['show_address'], showAddress);
    showWebsite = _boolOf(m, ['show_website'], showWebsite);
    showCustomerInfo = _boolOf(m, ['show_customer_info'], showCustomerInfo);
    showDiscount = _boolOf(m, ['show_discount'], showDiscount);
    showDeliveryCharge = _boolOf(m, [
      'show_delivery_charge',
    ], showDeliveryCharge);
    showPaymentSummary = _boolOf(m, [
      'show_payment_summary',
    ], showPaymentSummary);
    showSignature = _boolOf(m, ['show_signature'], showSignature);
    showFooterNote = _boolOf(m, ['show_footer_note'], showFooterNote);
    shopPhone = apiStr(m, ['shop_phone', 'phone', 'phone1'], shopPhone);
    shopPhone2 = apiStr(m, ['shop_phone2', 'phone2'], shopPhone2);
    shopEmail = apiStr(m, ['shop_email', 'email'], shopEmail);
    shopAddress = apiStr(m, ['shop_address', 'address'], shopAddress);
    shopWebsite = apiStr(m, ['shop_website', 'website'], shopWebsite);
    footerNote = apiStr(m, ['footer_note'], footerNote);
    defaultPaperSize = apiStr(m, [
      'paper_size',
      'default_paper_size',
    ], defaultPaperSize);
  }

  /// Load from GET invoice-settings (refresh cache first, then a
  /// direct fetch so the screen is correct even before refresh).
  static Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    _apply(PartnerFinanceService.invoiceSettingsData);
    try {
      final res = await ApiService.get('invoice-settings');
      final m = ApiService.mapOf(res, ['invoice_settings', 'settings']);
      PartnerFinanceService.invoiceSettingsData = m;
      _apply(m);
    } on ApiException {
      // Keep account-derived defaults below; save will surface errors.
    }
    final acc = AuthService.cachedAccount;
    if (acc != null) {
      if (shopPhone.isEmpty) shopPhone = acc.phone;
      if (shopEmail.isEmpty) shopEmail = acc.email;
      if (shopAddress.isEmpty) shopAddress = acc.address;
    }
    _loaded = true;
  }

  /// Save to POST invoice-settings. Returns true only on API success.
  static Future<bool> save() async {
    try {
      await ApiService.post('invoice-settings', {
        'show_logo': showLogo ? 1 : 0,
        'show_business_name': showBusinessName ? 1 : 0,
        'show_phone1': showPhone1 ? 1 : 0,
        'show_phone2': showPhone2 ? 1 : 0,
        'show_email': showEmail ? 1 : 0,
        'show_address': showAddress ? 1 : 0,
        'show_website': showWebsite ? 1 : 0,
        'show_customer_info': showCustomerInfo ? 1 : 0,
        'show_discount': showDiscount ? 1 : 0,
        'show_delivery_charge': showDeliveryCharge ? 1 : 0,
        'show_payment_summary': showPaymentSummary ? 1 : 0,
        'show_signature': showSignature ? 1 : 0,
        'show_footer_note': showFooterNote ? 1 : 0,
        'shop_phone': shopPhone,
        'shop_phone2': shopPhone2,
        'shop_email': shopEmail,
        'shop_address': shopAddress,
        'shop_website': shopWebsite,
        'footer_note': footerNote,
        'paper_size': defaultPaperSize,
      });
      _loaded = true;
      return true;
    } on ApiException catch (e) {
      ApiService.showNotice(e.message);
      return false;
    }
  }
}

/// Full-page Invoice Setup screen matching the uploaded screenshot:
/// Live real-time Invoice Preview on top + Display Settings switches below + "সেটআপ সংরক্ষণ করুন".
class InvoiceSettingsScreen extends StatefulWidget {
  const InvoiceSettingsScreen({super.key});

  @override
  State<InvoiceSettingsScreen> createState() => _InvoiceSettingsScreenState();
}

class _InvoiceSettingsScreenState extends State<InvoiceSettingsScreen> {
  static const Color _navyPrimary = Color(0xFF0A3D7A);

  final _phone1Ctrl = TextEditingController();
  final _phone2Ctrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _webCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await InvoiceSettings.load();
    _phone1Ctrl.text = InvoiceSettings.shopPhone;
    _phone2Ctrl.text = InvoiceSettings.shopPhone2;
    _emailCtrl.text = InvoiceSettings.shopEmail;
    _addrCtrl.text = InvoiceSettings.shopAddress;
    _webCtrl.text = InvoiceSettings.shopWebsite;
    _footerCtrl.text = InvoiceSettings.footerNote;
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _phone1Ctrl.dispose();
    _phone2Ctrl.dispose();
    _emailCtrl.dispose();
    _addrCtrl.dispose();
    _webCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAll() async {
    InvoiceSettings.shopPhone = _phone1Ctrl.text.trim();
    InvoiceSettings.shopPhone2 = _phone2Ctrl.text.trim();
    InvoiceSettings.shopEmail = _emailCtrl.text.trim();
    InvoiceSettings.shopAddress = _addrCtrl.text.trim();
    InvoiceSettings.shopWebsite = _webCtrl.text.trim();
    InvoiceSettings.footerNote = _footerCtrl.text.trim();
    final ok = await InvoiceSettings.save();
    if (!mounted || !ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ইনভয়েস সেটিংস সার্ভারে সংরক্ষণ হয়েছে'),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final surfaceBg = isDark
        ? const Color(0xFF0D1526)
        : const Color(0xFFF4F6FA);
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final shopName = PartnerFinanceService.activeOutletName;

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'ইনভয়েস সেটআপ',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'সেটআপ সংরক্ষণ করুন',
            icon: const Icon(
              Icons.check_circle_outline_rounded,
              color: _navyPrimary,
            ),
            onPressed: _loading ? null : _saveAll,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── 1. LIVE INVOICE PREVIEW CARD (Exact Screenshot Style) ──
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.14 : 0.04,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'প্রিভিউ',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: _navyPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '* এটি একটি নমুনা লেআউট যা দেখায় আপনার নির্বাচিত তথ্য...',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: mutedCol,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (InvoiceSettings.showLogo)
                                          const Icon(
                                            Icons.storefront_rounded,
                                            size: 28,
                                            color: _navyPrimary,
                                          ),
                                        const Spacer(),
                                        const Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              'ইনভয়েস',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                                color: _navyPrimary,
                                              ),
                                            ),
                                            Text(
                                              '#INV-2026-001 | আজ',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    if (InvoiceSettings.showBusinessName)
                                      Text(
                                        shopName,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    if (InvoiceSettings.showAddress &&
                                        _addrCtrl.text.trim().isNotEmpty)
                                      Text(
                                        _addrCtrl.text.trim(),
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    if (InvoiceSettings.showPhone1 &&
                                        _phone1Ctrl.text.trim().isNotEmpty)
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.phone_android_rounded,
                                            size: 11,
                                            color: Color(0xFF475569),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            _phone1Ctrl.text.trim(),
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                        ],
                                      ),
                                    if (InvoiceSettings.showPhone2 &&
                                        _phone2Ctrl.text.trim().isNotEmpty)
                                      Text(
                                        'ফোন ২: ${_phone2Ctrl.text.trim()}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    if (InvoiceSettings.showEmail &&
                                        _emailCtrl.text.trim().isNotEmpty)
                                      Text(
                                        _emailCtrl.text.trim(),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    if (InvoiceSettings.showWebsite &&
                                        _webCtrl.text.trim().isNotEmpty)
                                      Text(
                                        _webCtrl.text.trim(),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: _navyPrimary,
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'প্রাপক: রহিম ট্রেডার্স (Sample Customer)',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    // Sample Table
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      color: const Color(0xFFF1F5F9),
                                      child: const Row(
                                        children: [
                                          Expanded(
                                            flex: 4,
                                            child: Text(
                                              'পণ্য (Item)',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              'পরিমাণ',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              'মূল্য',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              'মোট',
                                              textAlign: TextAlign.right,
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    _previewRow(
                                      'টি-শার্ট (Product A)',
                                      '২ পিস',
                                      '৳ ৫০০',
                                      '৳ ১,০০০',
                                    ),
                                    _previewRow(
                                      'জিন্স প্যান্ট (Product B)',
                                      '১ পিস',
                                      '৳ ১,৫০০',
                                      '৳ ১,৫০০',
                                    ),
                                    const Divider(
                                      height: 12,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            InvoiceSettings.showFooterNote
                                                ? _footerCtrl.text.trim()
                                                : '',
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              fontStyle: FontStyle.italic,
                                              color: Color(0xFF64748B),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const Text(
                                          'সর্বমোট: ৳ ২,৫০০',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            color: _navyPrimary,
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

                        // ── 2. DISPLAY SETTINGS CARD (Exact Screenshot Switches) ──
                        Container(
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.14 : 0.04,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.settings_display_outlined,
                                        size: 18,
                                        color: _navyPrimary,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'ডিসপ্লে সেটিংস',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Divider(height: 1, color: borderCol),
                                _switchItem(
                                  'লোগো দেখান',
                                  InvoiceSettings.showLogo,
                                  (v) => setState(
                                    () => InvoiceSettings.showLogo = v,
                                  ),
                                ),
                                _switchItem(
                                  'ব্যবসার নাম দেখান',
                                  InvoiceSettings.showBusinessName,
                                  (v) => setState(
                                    () => InvoiceSettings.showBusinessName = v,
                                  ),
                                ),
                                _switchItem(
                                  'ফোন ১ দেখান',
                                  InvoiceSettings.showPhone1,
                                  (v) => setState(
                                    () => InvoiceSettings.showPhone1 = v,
                                  ),
                                ),
                                _switchItem(
                                  'ফোন ২ দেখান',
                                  InvoiceSettings.showPhone2,
                                  (v) => setState(
                                    () => InvoiceSettings.showPhone2 = v,
                                  ),
                                ),
                                _switchItem(
                                  'ইমেইল দেখান',
                                  InvoiceSettings.showEmail,
                                  (v) => setState(
                                    () => InvoiceSettings.showEmail = v,
                                  ),
                                ),
                                _switchItem(
                                  'ঠিকানা দেখান',
                                  InvoiceSettings.showAddress,
                                  (v) => setState(
                                    () => InvoiceSettings.showAddress = v,
                                  ),
                                ),
                                _switchItem(
                                  'ওয়েবসাইট দেখান',
                                  InvoiceSettings.showWebsite,
                                  (v) => setState(
                                    () => InvoiceSettings.showWebsite = v,
                                  ),
                                ),
                                _switchItem(
                                  'সিল ও স্বাক্ষর ঘর দেখান',
                                  InvoiceSettings.showSignature,
                                  (v) => setState(
                                    () => InvoiceSettings.showSignature = v,
                                  ),
                                ),
                                _switchItem(
                                  'ধন্যবাদ বার্তা দেখান',
                                  InvoiceSettings.showFooterNote,
                                  (v) => setState(
                                    () => InvoiceSettings.showFooterNote = v,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // ── 3. Editable Contact Info Card ──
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
                                'দোকানের তথ্য এডিট করুন',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _phone1Ctrl,
                                keyboardType: TextInputType.phone,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'ফোন ১',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _phone2Ctrl,
                                keyboardType: TextInputType.phone,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'ফোন ২ (ঐচ্ছিক)',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _addrCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'ঠিকানা',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _emailCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'ইমেইল',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _webCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'ওয়েবসাইট',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _footerCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'নিচের বার্তা',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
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

                // ── Pinned Bottom Navy Button: সেটআপ সংরক্ষণ করুন ──
                Container(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    10,
                    14,
                    MediaQuery.of(context).padding.bottom + 12,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border(top: BorderSide(color: borderCol)),
                  ),
                  child: ElevatedButton(
                    onPressed: _saveAll,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _navyPrimary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'সেটআপ সংরক্ষণ করুন',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _previewRow(String name, String qty, String price, String total) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              name,
              style: const TextStyle(fontSize: 9.5, color: Color(0xFF334155)),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              qty,
              style: const TextStyle(fontSize: 9.5, color: Color(0xFF334155)),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              price,
              style: const TextStyle(fontSize: 9.5, color: Color(0xFF334155)),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              total,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchItem(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      dense: true,
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      value: value,
      activeThumbColor: _navyPrimary,
      onChanged: onChanged,
    );
  }
}
