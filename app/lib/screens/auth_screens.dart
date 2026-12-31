import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/business_category_dropdown.dart';
import 'doctor_dashboard_screen.dart';
import 'main_navigation_screen.dart';
import 'role_dashboards.dart';
import 'staff_login_screen.dart';

const _brand = Color(0xFF0047AB);
const _accent = Color(0xFFFF7300);

/// Entry gate: logged in -> existing app, otherwise -> Login.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AuthAccount?>(
      future: AuthService.currentAccount(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: _brand)),
          );
        }
        if (snapshot.data != null) return const MainNavigationScreen();
        return const LoginScreen();
      },
    );
  }
}

void _goHome(BuildContext context) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
    (_) => false,
  );
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// EN | বাংলা switcher; choice is persisted.
class LanguageSwitcher extends StatelessWidget {
  const LanguageSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: authLanguageNotifier,
      builder: (context, language, _) {
        Widget option(AppLanguage value, String label) {
          final selected = language == value;
          return InkWell(
            key: ValueKey('lang-${value.name}'),
            onTap: () => AuthService.setLanguage(value),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? _brand : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : _brand,
                ),
              ),
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD7E3F5)),
          ),
          padding: const EdgeInsets.all(3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 6, right: 2),
                child: Icon(Icons.language_rounded, size: 16, color: _brand),
              ),
              option(AppLanguage.en, 'EN'),
              option(AppLanguage.bn, 'বাংলা'),
            ],
          ),
        );
      },
    );
  }
}

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({
    required this.strings,
    required this.title,
    required this.subtitle,
    required this.child,
    this.isLoading = false,
    this.showLogoCard = true,
  });

  final AuthStrings strings;
  final String title;
  final String subtitle;
  final Widget child;
  final bool isLoading;
  final bool showLogoCard;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? null : const Color(0xFFF4F7FC),
      body: Stack(
        children: [
          SafeArea(
            child: Align(
              alignment: showLogoCard ? Alignment.center : Alignment.topCenter,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, showLogoCard ? 12 : 10, 20, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (Navigator.of(context).canPop())
                            const BackButton(color: _brand),
                          const Spacer(),
                          const LanguageSwitcher(),
                        ],
                      ),
                      if (!showLogoCard) ...[
                        const SizedBox(height: 6),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFD7E3F5),
                              ),
                            ),
                            child: Image.asset(
                              'assets/images/app_logo.png',
                              height: 44,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.handshake_rounded,
                                size: 32,
                                color: _brand,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      if (showLogoCard) ...[
                        Container(
                          padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFFE1EAF6)),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x140047AB),
                                blurRadius: 18,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Image.asset(
                                'assets/images/app_logo.png',
                                height: 92,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.handshake_rounded,
                                  size: 64,
                                  color: _brand,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                height: 4,
                                width: 72,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [_brand, Color.fromARGB(255, 255, 0, 0)],
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'প্রিয়ডিল অ্যাপ',
                                style: TextStyle(
                                  color: _brand,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                strings.tagline,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xFF5B6B82)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                      Text(
                        title,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark ? null : _brand,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                      color: isDark ? Colors.white70 : const Color(0xFF5B6B82),
                    ),
                  ),
                  const SizedBox(height: 18),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
          if (isLoading)
            Positioned.fill(
              child: Container(
                color: const Color(0xCC0A192F),
                alignment: Alignment.center,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x330047AB),
                        blurRadius: 28,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          const SizedBox(
                            width: 84,
                            height: 84,
                            child: CircularProgressIndicator(
                              strokeWidth: 4,
                              color: _brand,
                            ),
                          ),
                          Image.asset(
                            'assets/images/app_logo.png',
                            height: 48,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.handshake_rounded,
                              size: 40,
                              color: _brand,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'প্রিয়ডিল অ্যাপ',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: _brand,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'আপনার অ্যাকাউন্ট যাচাই করা হচ্ছে...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) {
  return InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: _brand),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFD7E3F5)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _brand, width: 1.6),
    ),
  );
}

Widget _primaryButton({
  required String label,
  required bool busy,
  required VoidCallback onPressed,
}) {
  return FilledButton(
    onPressed: busy ? null : onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: _accent,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        fontFamilyFallback: ['NotoSansBengali'],
      ),
    ),
    child: busy
        ? const SizedBox(
            height: 22,
            width: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : Text(label),
  );
}

Widget _secondaryButton({
  required String label,
  required VoidCallback onPressed,
}) {
  return OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: _brand,
      side: const BorderSide(color: _brand),
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        fontFamilyFallback: ['NotoSansBengali'],
      ),
    ),
    child: Text(label),
  );
}

Widget _passwordField({
  required TextEditingController controller,
  required String label,
  required bool obscure,
  required VoidCallback toggleObscure,
  required AuthStrings strings,
  String? Function(String?)? validator,
}) {
  return TextFormField(
    controller: controller,
    obscureText: obscure,
    maxLength: 6,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    textInputAction: TextInputAction.done,
    decoration: _decoration(
      label,
      Icons.lock_outline_rounded,
      suffix: IconButton(
        icon: Icon(
          obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: _brand,
        ),
        onPressed: toggleObscure,
      ),
    ).copyWith(counterText: ''),
    validator:
        validator ??
        (v) {
          final val = (v ?? '').trim();
          if (val.isEmpty) return strings.passwordRequired;
          if (!RegExp(r'^\d{6}$').hasMatch(val)) {
            return 'পাসওয়ার্ড অবশ্যই ঠিক ৬ সংখ্যার (০-৯) হতে হবে';
          }
          return null;
        },
  );
}

String? _emailValidator(AuthStrings s, String? v) {
  final value = (v ?? '').trim();
  if (value.isEmpty) return s.emailRequired;
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
    return s.emailInvalid;
  }
  return null;
}

String? _phoneValidator(AuthStrings s, String? v) {
  final value = AuthService.normalizePhone(v ?? '');
  if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(value)) return s.phoneInvalid;
  return null;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _savedLoginIdKey = 'priyodeal_last_login_identifier_v1';
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSavedIdentifier();
  }

  Future<void> _loadSavedIdentifier() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_savedLoginIdKey);
      if (saved != null && saved.trim().isNotEmpty && mounted) {
        setState(() => _identifier.text = saved.trim());
      }
    } catch (_) {}
  }

  Future<void> _persistIdentifier(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_savedLoginIdKey, id.trim());
    } catch (_) {}
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthStrings strings) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    // 1. Direct Staff Login (11-digit phone + 6-digit PIN with role-based access)
    final staffSession = await StaffSessionStore.verifyAndLogin(
      phone: _identifier.text.trim(),
      pin: _password.text.trim(),
    );
    if (staffSession != null) {
      await _persistIdentifier(_identifier.text);
      if (!mounted) return;
      setState(() => _busy = false);
      final sName = '${staffSession['name'] ?? 'স্টাফ'}';
      final sRole = '${staffSession['role'] ?? 'স্টাফ'}';
      _showMessage(
        context,
        strings.bn
            ? 'স্টাফ লগইন সফল: $sName ($sRole)'
            : 'Staff login successful: $sName ($sRole)',
      );
      _goHome(context);
      return;
    }
    // 2. Standard Owner / Personal / Doctor Account Login
    await StaffSessionStore.clearSession();
    try {
      await AuthService.login(
        identifier: _identifier.text,
        password: _password.text,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(context, e.message);
      return;
    }
    await _persistIdentifier(_identifier.text);
    if (!mounted) return;
    setState(() => _busy = false);
    _showMessage(context, strings.welcomeBack);
    _goHome(context);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: authLanguageNotifier,
      builder: (context, language, _) {
        final s = AuthStrings(language);
        return _AuthScaffold(
          strings: s,
          title: s.loginTitle,
          subtitle: s.loginSubtitle,
          isLoading: _busy,
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const ValueKey('login-identifier'),
                  controller: _identifier,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    s.emailOrMobile,
                    Icons.person_outline_rounded,
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? s.identifierRequired : null,
                ),
                const SizedBox(height: 14),
                _passwordField(
                  controller: _password,
                  label: s.password,
                  obscure: _obscure,
                  toggleObscure: () => setState(() => _obscure = !_obscure),
                  strings: s,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ForgetPasswordScreen(),
                      ),
                    ),
                    style: TextButton.styleFrom(foregroundColor: _brand),
                    child: Text(s.forgetLink),
                  ),
                ),
                _primaryButton(
                  label: s.loginButton,
                  busy: _busy,
                  onPressed: () => _submit(s),
                ),
                const SizedBox(height: 12),
                _secondaryButton(
                  label: s.noAccount,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RegisterScreen()),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _shop = TextEditingController();
  String _selectedDoctorSpecialty = DoctorAccountStore.specialties.first;
  String _selectedServiceCategory = 'ট্যুর অ্যান্ড ট্রাভেলস';
  static const List<String> _serviceCategories = [
    'ট্যুর অ্যান্ড ট্রাভেলস',
    'বাসা ভাড়া / টু-লেট',
  ];

  Future<void> _openSearchableOptionPicker({
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onSelected,
  }) async {
    String q = '';
    final picked = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setPage) {
            final filtered = q.isEmpty
                ? options
                : options
                    .where((o) => o.toLowerCase().contains(q.toLowerCase()))
                    .toList();
            return Scaffold(
              appBar: AppBar(
                title: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: TextField(
                      autofocus: true,
                      onChanged: (v) => setPage(() => q = v.trim()),
                      decoration: InputDecoration(
                        hintText: 'ক্যাটাগরি খুঁজুন...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'কোনো ক্যাটাগরি পাওয়া যায়নি',
                              style: TextStyle(color: Color(0xFF64748B)),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final item = filtered[i];
                              final sel = item == current;
                              return ListTile(
                                title: Text(
                                  item,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: sel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: sel ? _brand : null,
                                  ),
                                ),
                                trailing: sel
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: _brand,
                                        size: 21,
                                      )
                                    : const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 19,
                                        color: Color(0xFF94A3B8),
                                      ),
                                onTap: () => Navigator.pop(ctx, item),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (picked != null && mounted) {
      onSelected(picked);
    }
  }
  final _address = TextEditingController();
  final _referral = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  int? _businessCategoryId;
  String _accountType = 'personal'; // 'personal' | 'business' | 'doctor'
  String? _selectedRoleKey; // 'personal' | 'business' | 'doctor'
  String? _selectedCategoryTitle;

  bool get _isPersonal => _accountType == 'personal';

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _email,
      _shop,
      _address,
      _referral,
      _password,
      _confirm,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit(AuthStrings strings) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    String message;
    try {
      // Doctor / Tour / House-rent / Business are separate server roles.
      final effectiveType = _selectedRoleKey == 'service'
          ? (_selectedServiceCategory.contains('বাসা')
              ? 'house_rent'
              : 'tour')
          : _accountType;
      message = await AuthService.register(
        name: _name.text,
        phone: _phone.text,
        email: _email.text,
        password: _password.text,
        accountType: effectiveType,
        shopName: _selectedRoleKey == 'doctor'
            ? _selectedDoctorSpecialty
            : _shop.text,
        address: _address.text,
        referralCode: _referral.text,
        businessCategoryId: _selectedRoleKey == 'business'
            ? _businessCategoryId
            : null,
      );
      if (_selectedRoleKey == 'doctor') {
        await DoctorAccountStore.saveRegisteredDoctor(
          name: _name.text,
          phone: _phone.text,
          email: _email.text,
          qualification: '',
          specialty: _selectedDoctorSpecialty,
          chamber: '',
        );
      } else if (_selectedRoleKey == 'service') {
        await ServiceRoleStore.saveRole(
          phone: _phone.text,
          email: _email.text,
          role: _selectedServiceCategory.contains('বাসা')
              ? 'house_rent'
              : 'tour',
          orgName: _shop.text,
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(context, e.message);
      return;
    }
    if (!mounted) return;
    // Regular accounts activate directly without waiting for admin approval;
    // attempt immediate auto-login right after registration.
    try {
      final identifier = _phone.text.trim().isNotEmpty
          ? _phone.text.trim()
          : _email.text.trim();
      await AuthService.login(identifier: identifier, password: _password.text);
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.of(context).pop(true);
      return;
    } catch (_) {
      // Fallback: show success dialog and return to Login screen
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(strings.pendingTitle),
        content: Text(
          strings.bn
              ? 'আপনার অ্যাকাউন্ট সফলভাবে তৈরি হয়েছে! এখন সরাসরি লগইন করতে পারবেন।'
              : message,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(strings.ok),
          ),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  /// Clean 3-option Account Type Picker (Step 1 of Registration):
  /// ব্যক্তিগত অ্যাকাউন্ট | ব্যবসায়িক অ্যাকাউন্ট | ডাক্তার অ্যাকাউন্ট
  Widget _buildCategoryPickerStep(AuthStrings s) {
    final options = <({String key, String title, String subtitle, IconData icon, String accountType})>[
      (
        key: 'personal',
        title: s.bn ? 'ব্যক্তিগত অ্যাকাউন্ট' : 'Personal Account',
        subtitle: s.bn ? 'ব্যক্তিগত হিসাব, শপিং, ডাক্তার সিরিয়াল ও ওয়ালেট' : 'Personal ledger, shopping & wallet',
        icon: Icons.person_outline_rounded,
        accountType: 'personal',
      ),
      (
        key: 'business',
        title: s.bn ? 'ব্যবসায়িক অ্যাকাউন্ট' : 'Business Account',
        subtitle: s.bn ? 'দোকান, ব্যবসা ও অনলাইন শপ পরিচালনা' : 'Shop, inventory & online store',
        icon: Icons.storefront_outlined,
        accountType: 'business',
      ),
      (
        key: 'doctor',
        title: s.bn ? 'ডাক্তার অ্যাকাউন্ট' : 'Doctor Account',
        subtitle: s.bn ? 'চেম্বার, সিরিয়াল ও রোগী ব্যবস্থাপনা' : 'Chamber, serial & patients',
        icon: Icons.medical_services_outlined,
        accountType: 'doctor',
      ),
      (
        key: 'service',
        title: s.bn ? 'সার্ভিস অ্যাকাউন্ট' : 'Service Account',
        subtitle: s.bn
            ? 'ট্যুর অ্যান্ড ট্রাভেলস ও বাসা ভাড়া / টু-লেট'
            : 'Tours & travels and house rent / to-let',
        icon: Icons.miscellaneous_services_rounded,
        accountType: 'business',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...options.map(
          (it) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                setState(() {
                  _selectedRoleKey = it.key;
                  _accountType = it.accountType;
                  _businessCategoryId = null;
                  _selectedCategoryTitle = it.title;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD7E3F5)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: _brand.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(it.icon, size: 21, color: _brand),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            it.title,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            it.subtitle,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: _brand),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _secondaryButton(
          label: s.bn
              ? 'আগে থেকেই অ্যাকাউন্ট আছে? লগইন করুন'
              : 'Already have an account? Login',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: authLanguageNotifier,
      builder: (context, language, _) {
        final s = AuthStrings(language);
        return _AuthScaffold(
          strings: s,
          title: s.registerTitle,
          showLogoCard: false,
          subtitle: _selectedCategoryTitle == null
              ? (s.bn
                  ? 'প্রথমে আপনার অ্যাকাউন্টের ক্যাটাগরি নির্বাচন করুন'
                  : 'First choose your account category')
              : s.registerSubtitle,
          isLoading: _busy,
          child: _selectedCategoryTitle == null
              ? _buildCategoryPickerStep(s)
              : Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Selected Category Header Pill with Change button
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: _brand.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: _brand.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _isPersonal
                                  ? Icons.person_outline_rounded
                                  : Icons.storefront_outlined,
                              size: 19,
                              color: _brand,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _selectedCategoryTitle!,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _brand,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => setState(
                                () => _selectedCategoryTitle = null,
                              ),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: _accent,
                              ),
                              child: Text(
                                s.bn ? 'পরিবর্তন' : 'Change',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // 1. Category selector at the very top for Business, Doctor & Service accounts
                      if (_selectedRoleKey == 'business') ...[
                        BusinessCategoryDropdown(
                          bn: s.bn,
                          authStyle: true,
                          selectedId: _businessCategoryId,
                          onChanged: (value) =>
                              setState(() => _businessCategoryId = value),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_selectedRoleKey == 'doctor') ...[
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _openSearchableOptionPicker(
                            title: s.bn
                                ? 'ডাক্তারের ক্যাটাগরি নির্বাচন করুন'
                                : 'Select Doctor Category',
                            options: DoctorAccountStore.specialties,
                            current: _selectedDoctorSpecialty,
                            onSelected: (v) =>
                                setState(() => _selectedDoctorSpecialty = v),
                          ),
                          child: InputDecorator(
                            decoration: _decoration(
                              s.bn
                                  ? 'ডাক্তারের ক্যাটাগরি (স্পেশালিটি)'
                                  : 'Doctor Category',
                              Icons.local_hospital_outlined,
                              suffix: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _brand,
                              ),
                            ),
                            child: Text(
                              _selectedDoctorSpecialty,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_selectedRoleKey == 'service') ...[
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _openSearchableOptionPicker(
                            title: s.bn
                                ? 'সার্ভিসের ক্যাটাগরি নির্বাচন করুন'
                                : 'Select Service Category',
                            options: _serviceCategories,
                            current: _selectedServiceCategory,
                            onSelected: (v) =>
                                setState(() => _selectedServiceCategory = v),
                          ),
                          child: InputDecorator(
                            decoration: _decoration(
                              s.bn ? 'সার্ভিসের ক্যাটাগরি' : 'Service Category',
                              Icons.miscellaneous_services_rounded,
                              suffix: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _brand,
                              ),
                            ),
                            child: Text(
                              _selectedServiceCategory,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const ValueKey('register-service-shop'),
                          controller: _shop,
                          textInputAction: TextInputAction.next,
                          decoration: _decoration(
                            s.bn ? 'প্রতিষ্ঠানের নাম' : 'Organization Name',
                            Icons.business_outlined,
                          ),
                          validator: (v) => (v ?? '').trim().isEmpty
                              ? s.shopNameRequired
                              : null,
                        ),
                        const SizedBox(height: 14),
                      ],
                // 3. Name (role-specific label: মালিকের নাম / ডাক্তারের নাম / পুরো নাম)
                TextFormField(
                  key: const ValueKey('register-name'),
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    (_selectedRoleKey == 'business' ||
                            _selectedRoleKey == 'service')
                        ? (s.bn ? 'মালিকের নাম' : 'Owner Name')
                        : (_selectedRoleKey == 'doctor'
                            ? (s.bn ? 'ডাক্তারের নাম' : 'Doctor Name')
                            : s.fullName),
                    Icons.person_outline_rounded,
                  ),
                  validator: (v) =>
                      (v ?? '').trim().length < 3 ? s.nameRequired : null,
                ),
                // 4. Institution Name (Business only; Service already has it right below Category)
                if (_selectedRoleKey == 'business') ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('register-shop'),
                    controller: _shop,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration(
                      s.bn ? 'প্রতিষ্ঠানের নাম' : 'Organization Name',
                      Icons.storefront_outlined,
                    ),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? s.shopNameRequired : null,
                  ),
                ],
                const SizedBox(height: 14),
                // 5. Phone
                TextFormField(
                  key: const ValueKey('register-phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(s.mobile, Icons.phone_outlined),
                  validator: (v) => _phoneValidator(s, v),
                ),
                const SizedBox(height: 14),
                // 6. Email
                TextFormField(
                  key: const ValueKey('register-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(s.email, Icons.email_outlined),
                  validator: (v) => _emailValidator(s, v),
                ),
                const SizedBox(height: 14),
                // 7. Address
                TextFormField(
                  key: const ValueKey('register-address'),
                  controller: _address,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    s.address,
                    Icons.location_on_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                // 8. Optional Referral Code
                TextFormField(
                  key: const ValueKey('register-referral'),
                  controller: _referral,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    s.referralCode,
                    Icons.card_giftcard_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                _passwordField(
                  controller: _password,
                  label: s.password,
                  obscure: _obscure,
                  toggleObscure: () => setState(() => _obscure = !_obscure),
                  strings: s,
                ),
                const SizedBox(height: 14),
                _passwordField(
                  controller: _confirm,
                  label: s.confirmPassword,
                  obscure: _obscure,
                  toggleObscure: () => setState(() => _obscure = !_obscure),
                  strings: s,
                  validator: (v) =>
                      v != _password.text ? s.passwordMismatch : null,
                ),
                const SizedBox(height: 20),
                _primaryButton(
                  label: s.registerButton,
                  busy: _busy,
                  onPressed: () => _submit(s),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: _brand),
                  child: Text(s.haveAccount),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ForgetPasswordScreen extends StatefulWidget {
  const ForgetPasswordScreen({super.key});

  @override
  State<ForgetPasswordScreen> createState() => _ForgetPasswordScreenState();
}

class _ForgetPasswordScreenState extends State<ForgetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  int _step = 0; // 0 email -> 1 OTP -> 2 new password

  @override
  void dispose() {
    for (final c in [_email, _otp, _newPassword, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit(AuthStrings strings) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      if (_step == 0) {
        await AuthService.forgotRequest(_email.text);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _step = 1;
        });
        _showMessage(context, strings.otpSent);
        return;
      }
      if (_step == 1) {
        await AuthService.forgotVerify(_email.text, _otp.text);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _step = 2;
        });
        return;
      }
      await AuthService.forgotReset(_email.text, _otp.text, _newPassword.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(context, e.message);
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _showMessage(context, strings.resetDone);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: authLanguageNotifier,
      builder: (context, language, _) {
        final s = AuthStrings(language);
        return _AuthScaffold(
          strings: s,
          title: s.forgetTitle,
          subtitle: s.forgetSubtitle,
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const ValueKey('forget-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(s.email, Icons.email_outlined),
                  validator: (v) => _emailValidator(s, v),
                ),
                if (_step >= 1) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('forget-otp'),
                    controller: _otp,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration(s.otp, Icons.pin_outlined),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? s.otpRequired : null,
                  ),
                ],
                if (_step >= 2) ...[
                  const SizedBox(height: 14),
                  _passwordField(
                    controller: _newPassword,
                    label: s.newPassword,
                    obscure: _obscure,
                    toggleObscure: () => setState(() => _obscure = !_obscure),
                    strings: s,
                  ),
                  const SizedBox(height: 14),
                  _passwordField(
                    controller: _confirm,
                    label: s.confirmNewPassword,
                    obscure: _obscure,
                    toggleObscure: () => setState(() => _obscure = !_obscure),
                    strings: s,
                    validator: (v) =>
                        v != _newPassword.text ? s.passwordMismatch : null,
                  ),
                ],
                const SizedBox(height: 20),
                _primaryButton(
                  label: _step == 0
                      ? s.sendOtp
                      : (_step == 1 ? s.verifyOtp : s.resetButton),
                  busy: _busy,
                  onPressed: () => _submit(s),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: _brand),
                  child: Text(s.backToLogin),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
