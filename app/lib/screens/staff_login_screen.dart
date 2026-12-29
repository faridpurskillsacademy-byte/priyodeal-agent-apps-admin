import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';

/// Persists the currently logged-in Staff session (if switched into Staff mode).
class StaffSessionStore {
  static const String _sessionKey = 'active_staff_session_v1';
  static const String _credsKey = 'staff_login_credentials_v1';

  static Map<String, dynamic>? activeStaff;

  static Future<Map<String, dynamic>?> loadSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionKey);
      if (raw != null && raw.isNotEmpty) {
        activeStaff = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return activeStaff;
      }
    } catch (_) {}
    activeStaff = null;
    return null;
  }

  static Future<void> clearSession() async {
    activeStaff = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    } catch (_) {}
  }

  /// Verifies 11-digit phone and 6-digit PIN against locally saved staff
  /// credentials created in Staff & Role Access (ERP).
  static Future<Map<String, dynamic>?> verifyAndLogin({
    required String phone,
    required String pin,
  }) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final cleanPin = pin.trim();
    if (cleanPhone.length != 11 || cleanPin.length != 6) return null;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_credsKey);
      if (raw == null || raw.isEmpty) return null;
      final list = (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      for (final item in list) {
        final savedPhone =
            '${item['phone'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
        final savedPin = '${item['password'] ?? item['pin'] ?? ''}'.trim();
        if (savedPhone == cleanPhone && savedPin == cleanPin) {
          final session = {
            ...item,
            'loggedInAt': DateTime.now().toIso8601String(),
          };
          activeStaff = session;
          await prefs.setString(_sessionKey, jsonEncode(session));
          return session;
        }
      }
    } catch (_) {}
    return null;
  }
}

/// Dedicated Staff Login screen accessible from Business Profile.
/// Uses 11-digit phone number + 6-digit PIN set up by the shop owner.
class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({super.key});

  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = await StaffSessionStore.verifyAndLogin(
      phone: _phoneCtrl.text.trim(),
      pin: _pinCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (session == null) {
      setState(() {
        _error =
            'ফোন নম্বর বা ৬ সংখ্যার পিন কোড সঠিক নয়। প্রথমে "কর্মচারী ও রোল অ্যাক্সেস" থেকে স্টাফ যুক্ত করুন।';
      });
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'স্বাগতম ${session['name'] ?? 'স্টাফ'}! স্টাফ হিসেবে লগইন সফল হয়েছে ✓',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
    Navigator.of(context).pop(session);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'স্টাফ লগইন',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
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
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: Colors.white24,
                    child: Icon(
                      Icons.badge_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'কর্মচারী লগইন',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          '১১ সংখ্যার মোবাইল নম্বর এবং ৬ সংখ্যার পিন কোড দিয়ে লগইন করুন',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    decoration: InputDecoration(
                      labelText: 'স্টাফের মোবাইল নম্বর (১১ সংখ্যা) *',
                      hintText: '01XXXXXXXXX',
                      counterText: '',
                      prefixIcon: const Icon(
                        Icons.phone_android_rounded,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                    validator: (v) {
                      final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      if (d.length != 11 || !d.startsWith('01')) {
                        return 'সঠিক ১১ সংখ্যার মোবাইল নম্বর দিন';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _pinCtrl,
                    obscureText: _obscure,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: InputDecoration(
                      labelText: '৬ সংখ্যার পিন কোড *',
                      hintText: '••••••',
                      counterText: '',
                      prefixIcon: const Icon(
                        Icons.lock_outline_rounded,
                        size: 20,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 19,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                    validator: (v) {
                      final d = (v ?? '').trim();
                      if (d.length != 6) {
                        return 'অবশ্যই ৬ সংখ্যার পিন কোড দিন';
                      }
                      return null;
                    },
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: PartnerTheme.dangerRose.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: PartnerTheme.dangerRose,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _submit,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.login_rounded, size: 19),
                    label: Text(
                      _busy ? 'যাচাই হচ্ছে...' : 'স্টাফ লগইন করুন',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'লগইন করার পর কর্মচারী কেবল তার জন্য নির্ধারিত মডিউল ও অ্যাক্সেসগুলো দেখতে ও ব্যবহার করতে পারবেন।',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: mutedCol),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
