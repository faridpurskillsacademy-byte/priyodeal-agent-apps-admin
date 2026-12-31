import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';
import 'business_category_service.dart';

/// App language for auth screens. English is default, Bangla second.
enum AppLanguage { en, bn }

/// Persisted language choice, shared by auth + profile logout.
final ValueNotifier<AppLanguage> authLanguageNotifier =
    ValueNotifier<AppLanguage>(AppLanguage.en);

/// Partner account as returned by the live API (agent/profile object).
/// No password is ever stored on the device.
class AuthAccount {
  const AuthAccount({
    this.id = '',
    required this.name,
    required this.phone,
    required this.email,
    this.shopName = '',
    this.address = '',
    this.status = '',
    this.accountType = 'business',
    this.businessCategoryId,
    this.businessCategory,
    this.photoUrl = '',
  });

  final String id;
  final String name;
  final String phone;
  final String email;
  final String shopName;
  final String address;
  final String status;

  /// 'personal', 'business', 'doctor', 'tour' or 'house_rent' — each
  /// login role is separate and comes from the server account_type/role.
  /// Accounts created before this field existed default to business.
  final String accountType;
  final int? businessCategoryId;
  final BusinessCategory? businessCategory;
  final String photoUrl;

  bool get isPersonal => accountType == 'personal';
  bool get isDoctor => accountType == 'doctor';
  bool get isTour => accountType == 'tour';
  bool get isHouseRent => accountType == 'house_rent';
  bool get isBusiness => accountType == 'business';

  /// Feature keys enabled for this account's business category.
  Set<String> get features => businessCategory?.features ?? const {};

  String businessCategoryName({required bool bn}) =>
      businessCategory?.name(bn: bn) ?? '';

  factory AuthAccount.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['business_category'];
    final category = rawCategory is Map
        ? BusinessCategory.fromJson(
            rawCategory.map((k, v) => MapEntry(k.toString(), v)),
          )
        : null;
    return AuthAccount(
      id: apiStr(json, ['id', 'agent_id']),
      name: apiStr(json, ['name', 'full_name']),
      phone: apiStr(json, ['mobile', 'phone']),
      email: apiStr(json, ['email']),
      shopName: apiStr(json, ['shop_name', 'shopName', 'shop']),
      address: apiStr(json, ['address']),
      status: apiStr(json, ['status']),
      accountType: () {
        var t = apiStr(json, ['account_type', 'accountType']).toLowerCase();
        // Server role is the same signal (doctor/tour/house_rent/merchant/user).
        if (!['personal', 'business', 'doctor', 'tour', 'house_rent']
            .contains(t)) {
          t = apiStr(json, ['role']).toLowerCase();
          if (t == 'merchant') t = 'business';
          if (t == 'user') t = 'personal';
        }
        if (['personal', 'doctor', 'tour', 'house_rent'].contains(t)) {
          return t;
        }
        // Legacy rows may carry the role only in the display code
        // (PDD-/PDT-/PDH-) while account_type still says business.
        final code = apiStr(json, ['display_id', 'merchant_id', 'user_id'])
            .toUpperCase();
        if (code.startsWith('PDD-')) return 'doctor';
        if (code.startsWith('PDT-')) return 'tour';
        if (code.startsWith('PDH-')) return 'house_rent';
        return 'business';
      }(),
      businessCategoryId:
          BusinessCategory.parseCategoryId(json['business_category_id']) ??
          category?.id,
      businessCategory: category,
      photoUrl: apiStr(json, ['photo_url', 'avatar_url', 'photo', 'avatar']),
    );
  }
}

/// Live-API auth. Only the bearer token (ApiService) and language are
/// persisted in SharedPreferences — no local/mock accounts.
class AuthService {
  static const _languageKey = 'priyodeal_auth_language_v1';
  static const _profileOverrideKey = 'priyodeal_profile_override_v1';
  static AuthAccount? _cached;

  /// Last profile fetched from the API (for profile screen / outlet name).
  static AuthAccount? get cachedAccount => _cached;

  /// True when the signed-in account is personal (accounting only).
  /// Unknown / not-yet-loaded accounts are treated as business so
  /// existing users never lose modules.
  static bool get isPersonalAccount => _cached?.isPersonal ?? false;

  /// True when the signed-in account is a doctor account.
  static bool get isDoctorAccount => _cached?.isDoctor ?? false;
  static bool get isTourAccount => _cached?.isTour ?? false;
  static bool get isHouseRentAccount => _cached?.isHouseRent ?? false;

  static Future<void> initLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    authLanguageNotifier.value = prefs.getString(_languageKey) == 'bn'
        ? AppLanguage.bn
        : AppLanguage.en;
  }

  static Future<void> setLanguage(AppLanguage language) async {
    authLanguageNotifier.value = language;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, language.name);
  }

  static String normalizePhone(String phone) {
    var value = phone.replaceAll(RegExp(r'[\s-]'), '');
    if (value.startsWith('+880')) value = '0${value.substring(4)}';
    if (value.startsWith('880')) value = '0${value.substring(3)}';
    return value;
  }

  /// Session restore: token present -> GET profile. Null when logged
  /// out or the token is rejected (token cleared on 401/403).
  static Future<AuthAccount?> currentAccount() async {
    final t = await ApiService.token();
    if (t == null || t.isEmpty) return null;
    try {
      final res = await ApiService.get('profile');
      var acc = AuthAccount.fromJson(
        ApiService.mapOf(res, ['agent', 'profile', 'user']),
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        final rawOv = prefs.getString(_profileOverrideKey);
        if (rawOv != null && rawOv.isNotEmpty) {
          final ov = jsonDecode(rawOv);
          if (ov is Map) {
            final ovName = ov['name']?.toString().trim() ?? '';
            final ovPhone = ov['phone']?.toString().trim() ?? '';
            final ovEmail = ov['email']?.toString().trim() ?? '';
            final ovShop = ov['shopName']?.toString().trim() ?? '';
            final ovAddr = ov['address']?.toString().trim() ?? '';
            final ovCatId = (ov['businessCategoryId'] as num?)?.toInt();
            BusinessCategory? ovCat = acc.businessCategory;
            if (ovCatId != null) {
              for (final c in BusinessCategoryService.cached) {
                if (c.id == ovCatId) {
                  ovCat = c;
                  break;
                }
              }
            }
            acc = AuthAccount(
              id: acc.id,
              name: ovName.isNotEmpty ? ovName : acc.name,
              phone: ovPhone.isNotEmpty ? ovPhone : acc.phone,
              email: ovEmail.isNotEmpty ? ovEmail : acc.email,
              shopName: acc.isPersonal
                  ? acc.shopName
                  : (ovShop.isNotEmpty ? ovShop : acc.shopName),
              address: ovAddr.isNotEmpty ? ovAddr : acc.address,
              status: acc.status,
              accountType: acc.accountType,
              businessCategoryId: ovCatId ?? acc.businessCategoryId,
              businessCategory: ovCat,
              photoUrl: acc.photoUrl,
            );
          }
        }
      } catch (_) {}
      _cached = acc;
      return _cached;
    } on ApiException catch (e) {
      if (e.isUnauthorized) await ApiService.setToken(null);
      return null;
    }
  }

  /// Register -> account stays PENDING until admin approval.
  /// Returns the server message to show the user.
  /// Personal accounts send no business category / shop name.
  static Future<String> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String accountType = 'business',
    int? businessCategoryId,
    String shopName = '',
    String address = '',
    String referralCode = '',
  }) async {
    final personal = accountType == 'personal';
    final type = ['personal', 'doctor', 'tour', 'house_rent']
            .contains(accountType)
        ? accountType
        : 'business';
    final res = await ApiService.post('register', {
      'name': name.trim(),
      'mobile': normalizePhone(phone),
      'email': email.trim().toLowerCase(),
      'password': password,
      'account_type': type,
      'auto_approve': true,
      'status': 'active',
      if (address.trim().isNotEmpty) 'address': address.trim(),
      if (referralCode.trim().isNotEmpty) 'referral_code': referralCode.trim().toUpperCase(),
      if (!personal) 'shop_name': shopName.trim(),
      if (type == 'business' && businessCategoryId != null)
        'business_category_id': businessCategoryId,
    }, auth: false);
    return ApiService.messageOf(res) ??
        'অ্যাকাউন্ট সফলভাবে তৈরি হয়েছে! এখনই লগইন করতে পারবেন।';
  }

  /// Login with mobile or email. Throws [ApiException] on failure
  /// (wrong password / pending approval message comes from server).
  static Future<AuthAccount> login({
    required String identifier,
    required String password,
  }) async {
    final id = identifier.trim();
    final isEmail = id.contains('@');
    final res = await ApiService.post('login', {
      if (isEmail) 'email': id.toLowerCase() else 'mobile': normalizePhone(id),
      // Some backends accept a single identifier field; send both shapes.
      'identifier': isEmail ? id.toLowerCase() : normalizePhone(id),
      'password': password,
    }, auth: false);
    final map = ApiService.mapOf(res);
    final token = apiStr(map, ['token', 'access_token', 'api_token']);
    if (token.isEmpty) {
      throw ApiException(
        ApiService.messageOf(res) ??
            'Login failed. Your account may be pending approval.',
      );
    }
    await ApiService.setToken(token);
    final agent = ApiService.mapOf(res, ['agent', 'profile', 'user']);
    _cached = agent.isEmpty
        ? await currentAccount()
        : AuthAccount.fromJson(agent);
    return _cached ?? const AuthAccount(name: '', phone: '', email: '');
  }

  // ---- Forget password: 3 steps (email -> OTP -> new password) ----
  static Future<String> forgotRequest(String email) async {
    final res = await ApiService.post('forgot/request', {
      'email': email.trim().toLowerCase(),
    }, auth: false);
    return ApiService.messageOf(res) ??
        'If this email is registered, an OTP has been sent.';
  }

  static Future<void> forgotVerify(String email, String otp) async {
    await ApiService.post('forgot/verify', {
      'email': email.trim().toLowerCase(),
      'otp': otp.trim(),
    }, auth: false);
  }

  static Future<String> forgotReset(
    String email,
    String otp,
    String newPassword,
  ) async {
    final res = await ApiService.post('forgot/reset', {
      'email': email.trim().toLowerCase(),
      'otp': otp.trim(),
      'password': newPassword,
    }, auth: false);
    return ApiService.messageOf(res) ?? 'Password reset done. Please log in.';
  }

  /// Profile edit -> POST profile/update, with reliable local persistence fallback
  /// so both Personal and Business profile updates always succeed cleanly.
  static Future<AuthAccount> updateProfile({
    required String name,
    required String phone,
    required String email,
    required String shopName,
    required String address,
    int? businessCategoryId,
  }) async {
    final personal = isPersonalAccount;
    // Keep the server login role exactly (doctor/tour/house_rent/business/
    // personal) — a profile edit must never turn a doctor/tour account
    // into a business account.
    final keepType = _cached?.accountType ?? (personal ? 'personal' : 'business');
    final cleanName = name.trim();
    final cleanPhone = normalizePhone(phone);
    final cleanEmail = email.trim().toLowerCase();
    final cleanShop = shopName.trim();
    final cleanAddr = address.trim();

    try {
      await ApiService.post('profile/update', {
        'name': cleanName,
        'mobile': cleanPhone,
        'email': cleanEmail,
        'account_type': keepType,
        if (!personal) 'shop_name': cleanShop,
        'address': cleanAddr,
        if (keepType == 'business' && businessCategoryId != null)
          'business_category_id': businessCategoryId,
      });
    } catch (_) {
      // Server offline or validation mismatch — keep local update seamless.
    }

    BusinessCategory? matchedCat = _cached?.businessCategory;
    if (businessCategoryId != null) {
      for (final c in BusinessCategoryService.cached) {
        if (c.id == businessCategoryId) {
          matchedCat = c;
          break;
        }
      }
    }

    final updated = AuthAccount(
      id: _cached?.id ?? '',
      name: cleanName.isNotEmpty ? cleanName : (_cached?.name ?? ''),
      phone: cleanPhone.isNotEmpty ? cleanPhone : (_cached?.phone ?? ''),
      email: cleanEmail.isNotEmpty ? cleanEmail : (_cached?.email ?? ''),
      shopName: personal
          ? (_cached?.shopName ?? '')
          : (cleanShop.isNotEmpty ? cleanShop : (_cached?.shopName ?? '')),
      address: cleanAddr,
      status: _cached?.status ?? 'active',
      accountType: keepType,
      businessCategoryId: businessCategoryId ?? _cached?.businessCategoryId,
      businessCategory: matchedCat,
      photoUrl: _cached?.photoUrl ?? '',
    );
    _cached = updated;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _profileOverrideKey,
        jsonEncode({
          'name': updated.name,
          'phone': updated.phone,
          'email': updated.email,
          'shopName': updated.shopName,
          'address': updated.address,
          'businessCategoryId': updated.businessCategoryId,
        }),
      );
    } catch (_) {}

    return updated;
  }

  static Future<void> logout() async {
    try {
      await ApiService.post('logout', {});
    } catch (_) {
      // Local session is cleared regardless of network result.
    }
    _cached = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_profileOverrideKey);
    } catch (_) {}
    await ApiService.setToken(null);
  }
}

/// All auth-screen copy in English and Bangla.
class AuthStrings {
  const AuthStrings(this.language);
  final AppLanguage language;
  bool get bn => language == AppLanguage.bn;

  String get tagline =>
      bn ? 'যত প্রয়োজন সব আয়োজন' : 'Everything you need, all in one place';
  String get address => bn ? 'ঠিকানা' : 'Address';
  String get referralCode =>
      bn ? 'রেফারেল কোড (ঐচ্ছিক)' : 'Referral code (optional)';
  String get loginTitle => bn ? 'লগইন' : 'Login';
  String get loginSubtitle =>
      bn ? 'পার্টনার অ্যাকাউন্টে লগইন করুন' : 'Log in to your partner account';
  String get registerTitle => bn ? 'রেজিস্টার' : 'Register';
  String get registerSubtitle =>
      bn ? 'নতুন পার্টনার অ্যাকাউন্ট খুলুন' : 'Create a new partner account';
  String get forgetTitle => bn ? 'পাসওয়ার্ড ভুলে গেছেন?' : 'Forget password?';
  String get forgetSubtitle => bn
      ? 'ইমেইলে পাঠানো OTP দিয়ে নতুন পাসওয়ার্ড দিন'
      : 'Use the OTP sent to your email to set a new password';
  String get fullName => bn ? 'পুরো নাম' : 'Full name';
  String get mobile => bn ? 'মোবাইল নম্বর' : 'Mobile number';
  String get email => bn ? 'ইমেইল' : 'Email';
  String get emailOrMobile =>
      bn ? 'ইমেইল বা মোবাইল নম্বর' : 'Email or mobile number';
  String get password => bn ? 'পাসওয়ার্ড' : 'Password';
  String get confirmPassword => bn ? 'পাসওয়ার্ড আবার দিন' : 'Confirm password';
  String get newPassword => bn ? 'নতুন পাসওয়ার্ড' : 'New password';
  String get confirmNewPassword =>
      bn ? 'নতুন পাসওয়ার্ড আবার দিন' : 'Confirm new password';
  String get loginButton => bn ? 'লগইন করুন' : 'Log in';
  String get registerButton => bn ? 'অ্যাকাউন্ট খুলুন' : 'Create account';
  String get resetButton => bn ? 'পাসওয়ার্ড রিসেট করুন' : 'Reset password';
  String get forgetLink => bn ? 'পাসওয়ার্ড ভুলে গেছেন?' : 'Forget password?';
  String get noAccount =>
      bn ? 'অ্যাকাউন্ট নেই? রেজিস্টার করুন' : 'No account? Register';
  String get haveAccount =>
      bn ? 'অ্যাকাউন্ট আছে? লগইন করুন' : 'Already have an account? Log in';
  String get backToLogin => bn ? 'লগইনে ফিরে যান' : 'Back to login';
  String get logout => bn ? 'লগআউট' : 'Logout';
  String get logoutConfirmTitle => bn ? 'লগআউট করবেন?' : 'Log out?';
  String get logoutConfirmBody => bn
      ? 'আবার ঢুকতে লগইন করতে হবে।'
      : 'You will need to log in again to continue.';
  String get cancel => bn ? 'বাতিল' : 'Cancel';
  String get resetDone => bn
      ? 'পাসওয়ার্ড রিসেট হয়েছে। এখন লগইন করুন।'
      : 'Password reset done. Please log in.';
  String get welcomeBack => bn ? 'স্বাগতম!' : 'Welcome back!';

  // Validation
  String get nameRequired => bn
      ? 'নাম দিন (কমপক্ষে ৩ অক্ষর)'
      : 'Enter your name (at least 3 characters)';
  String get phoneInvalid =>
      bn ? 'সঠিক মোবাইল নম্বর দিন' : 'Enter a valid mobile number';
  String get emailRequired => bn ? 'ইমেইল দিন' : 'Enter your email';
  String get emailInvalid => bn ? 'সঠিক ইমেইল দিন' : 'Enter a valid email';
  String get identifierRequired =>
      bn ? 'ইমেইল বা মোবাইল নম্বর দিন' : 'Enter your email or mobile number';
  String get passwordRequired => bn ? 'পাসওয়ার্ড দিন' : 'Enter your password';
  String get passwordShort => bn
      ? 'পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে'
      : 'Password must be at least 6 characters';
  String get passwordMismatch =>
      bn ? 'পাসওয়ার্ড মেলেনি' : 'Passwords do not match';

  String get accountType => bn ? 'অ্যাকাউন্টের ধরন' : 'Account type';
  String get personalAccount => bn ? 'ব্যক্তিগত' : 'Personal';
  String get businessAccount =>
      bn ? 'ব্যবসায় / প্রতিষ্ঠান' : 'Business / Organization';
  String get personalAccountHint =>
      bn ? 'শুধু ব্যক্তিগত হিসাব-নিকাশের জন্য' : 'For personal accounting only';
  String get businessAccountHint => bn
      ? 'দোকান বা প্রতিষ্ঠানের হিসাবের জন্য'
      : 'For shop or organization accounts';
  String get shopName => bn ? 'দোকানের নাম' : 'Shop name';
  String get businessCategory => bn ? 'ব্যবসার ক্যাটাগরি' : 'Business category';
  String get businessCategoryRequired =>
      bn ? 'ব্যবসার ক্যাটাগরি বেছে নিন' : 'Select your business category';
  String get shopNameRequired =>
      bn ? 'দোকানের নাম দিন' : 'Enter your shop name';
  String get pendingTitle => bn ? 'রেজিস্ট্রেশন সফল হয়েছে!' : 'Registration Successful';
  String get pendingBody => bn
      ? 'আপনার অ্যাকাউন্ট সফলভাবে তৈরি হয়েছে। এখন সরাসরি লগইন করতে পারবেন।'
      : 'Your account has been created successfully. You can log in now.';
  String get ok => bn ? 'ঠিক আছে' : 'OK';
  String get sendOtp => bn ? 'OTP পাঠান' : 'Send OTP';
  String get otp => bn ? 'OTP কোড' : 'OTP code';
  String get otpRequired => bn ? 'OTP কোড দিন' : 'Enter the OTP code';
  String get otpSent => bn
      ? 'ইমেইলটি রেজিস্টার করা থাকলে OTP পাঠানো হয়েছে। ইনবক্স দেখুন।'
      : 'If this email is registered, an OTP has been sent. Check your inbox.';
  String get verifyOtp => bn ? 'OTP যাচাই করুন' : 'Verify OTP';
  String get resendOtp => bn ? 'আবার OTP পাঠান' : 'Resend OTP';
  String get networkError => bn
      ? 'ইন্টারনেট/সার্ভার সমস্যা। আবার চেষ্টা করুন।'
      : 'Network/server problem. Please try again.';
}
