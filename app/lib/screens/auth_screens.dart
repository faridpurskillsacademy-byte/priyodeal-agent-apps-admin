import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/business_category_dropdown.dart';
import 'main_navigation_screen.dart';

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
  });

  final AuthStrings strings;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? null : const Color(0xFFF4F7FC),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                  const SizedBox(height: 14),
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
                          height: 96,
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
                              colors: [_brand, _accent],
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'PriyoDeal Partner',
                          style: TextStyle(
                            color: _brand,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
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
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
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
        fontWeight: FontWeight.w800,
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
    ),
    validator:
        validator ??
        (v) {
          if ((v ?? '').isEmpty) return strings.passwordRequired;
          if ((v ?? '').length < 6) return strings.passwordShort;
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
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthStrings strings) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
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
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  int? _businessCategoryId;
  String _accountType = 'business'; // 'personal' | 'business'

  bool get _isPersonal => _accountType == 'personal';

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _shop, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit(AuthStrings strings) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    String message;
    try {
      message = await AuthService.register(
        name: _name.text,
        phone: _phone.text,
        email: _email.text,
        password: _password.text,
        accountType: _accountType,
        shopName: _shop.text,
        businessCategoryId: _isPersonal ? null : _businessCategoryId,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(context, e.message);
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    // Account is pending admin approval — do not enter the app.
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(strings.pendingTitle),
        content: Text('${strings.pendingBody}\n\n$message'),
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

  /// ব্যক্তিগত / ব্যবসায়-প্রতিষ্ঠান selector, in the same pill style
  /// as the EN | বাংলা language switcher.
  Widget _accountTypeSelector(AuthStrings s) {
    Widget option(String value, String label, IconData icon) {
      final selected = _accountType == value;
      return Expanded(
        child: InkWell(
          key: ValueKey('register-account-type-$value'),
          onTap: () => setState(() => _accountType = value),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? _brand : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: selected ? Colors.white : _brand),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : _brand,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.accountType,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _brand,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD7E3F5)),
          ),
          padding: const EdgeInsets.all(3),
          child: Row(
            children: [
              option(
                'personal',
                s.personalAccount,
                Icons.person_outline_rounded,
              ),
              option('business', s.businessAccount, Icons.storefront_outlined),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isPersonal ? s.personalAccountHint : s.businessAccountHint,
          style: const TextStyle(fontSize: 11.5, color: Color(0xFF5B6B82)),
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
          subtitle: s.registerSubtitle,
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const ValueKey('register-name'),
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    s.fullName,
                    Icons.person_outline_rounded,
                  ),
                  validator: (v) =>
                      (v ?? '').trim().length < 3 ? s.nameRequired : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('register-phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(s.mobile, Icons.phone_outlined),
                  validator: (v) => _phoneValidator(s, v),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('register-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(s.email, Icons.email_outlined),
                  validator: (v) => _emailValidator(s, v),
                ),
                const SizedBox(height: 14),
                _accountTypeSelector(s),
                if (!_isPersonal) ...[
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('register-shop'),
                  controller: _shop,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    s.shopName,
                    Icons.storefront_outlined,
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? s.shopNameRequired : null,
                ),
                const SizedBox(height: 14),
                BusinessCategoryDropdown(
                  bn: s.bn,
                  authStyle: true,
                  selectedId: _businessCategoryId,
                  onChanged: (value) =>
                      setState(() => _businessCategoryId = value),
                ),
                ],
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
