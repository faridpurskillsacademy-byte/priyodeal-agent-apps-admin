import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:priyodeal_partner/screens/auth_screens.dart';
import 'package:priyodeal_partner/services/api_service.dart';
import 'package:priyodeal_partner/services/auth_service.dart';

import 'api_mock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    authLanguageNotifier.value = AppLanguage.en;
    ApiService.debugClient = ApiMock().client;
    await ApiService.setToken(null);
  });

  test('register pending, login, profile, OTP reset, logout (API)', () async {
    final msg = await AuthService.register(
      name: 'Rabby Islam',
      phone: '+8801712345678',
      email: 'Rabby@Example.com',
      password: 'secret1',
      shopName: 'Rabby Shop',
      businessCategoryId: 1,
    );
    expect(msg, contains('Pending'));
    // Pending account is NOT logged in.
    expect(await AuthService.currentAccount(), isNull);

    await expectLater(
      AuthService.register(
        name: 'Other',
        phone: '01812345678',
        email: 'test@priyodeal.com',
        password: 'secret1',
        shopName: 'X',
        businessCategoryId: 2,
      ),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      AuthService.login(identifier: '01712345678', password: 'wrong1'),
      throwsA(isA<ApiException>()),
    );
    final acc = await AuthService.login(
      identifier: '01712345678',
      password: 'secret1',
    );
    expect(acc.email, 'test@priyodeal.com');
    expect((await AuthService.currentAccount())?.shopName, 'Test Shop');

    final updated = await AuthService.updateProfile(
      name: 'Test Partner',
      phone: '01712345678',
      email: 'test@priyodeal.com',
      shopName: 'New Shop',
      address: 'Faridpur',
    );
    expect(updated.shopName, 'New Shop');

    await AuthService.forgotRequest('test@priyodeal.com');
    await expectLater(
      AuthService.forgotVerify('test@priyodeal.com', '000000'),
      throwsA(isA<ApiException>()),
    );
    await AuthService.forgotVerify('test@priyodeal.com', '123456');
    await AuthService.forgotReset('test@priyodeal.com', '123456', 'newpass1');

    await AuthService.logout();
    expect(await AuthService.currentAccount(), isNull);
  });

  test('language choice persists', () async {
    await AuthService.setLanguage(AppLanguage.bn);
    authLanguageNotifier.value = AppLanguage.en;
    await AuthService.initLanguage();
    expect(authLanguageNotifier.value, AppLanguage.bn);
  });

  testWidgets('login EN, switch to BN, register + forget screens bilingual', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsWidgets);
    expect(find.text('Email or mobile number'), findsOneWidget);
    expect(find.text('Forget password?'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('lang-bn')));
    await tester.pumpAndSettle();
    expect(find.text('লগইন'), findsWidgets);
    expect(find.text('ইমেইল বা মোবাইল নম্বর'), findsOneWidget);
    expect(find.text('পাসওয়ার্ড ভুলে গেছেন?'), findsOneWidget);

    // Empty submit shows Bangla validation.
    await tester.ensureVisible(find.text('লগইন করুন'));
    await tester.tap(find.text('লগইন করুন'));
    await tester.pumpAndSettle();
    expect(find.text('ইমেইল বা মোবাইল নম্বর দিন'), findsOneWidget);

    await tester.ensureVisible(find.text('অ্যাকাউন্ট নেই? রেজিস্টার করুন'));
    await tester.tap(find.text('অ্যাকাউন্ট নেই? রেজিস্টার করুন'));
    await tester.pumpAndSettle();
    expect(find.text('রেজিস্টার'), findsWidgets);
    expect(find.text('পুরো নাম'), findsOneWidget);
    expect(find.text('পাসওয়ার্ড আবার দিন'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('lang-en')));
    await tester.pumpAndSettle();
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Forget password?'));
    await tester.tap(find.text('Forget password?'));
    await tester.pumpAndSettle();
    // Step 1: email -> Send OTP (new password appears at step 3).
    expect(find.text('Send OTP'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('forget-email')),
      'test@priyodeal.com',
    );
    await tester.ensureVisible(find.text('Send OTP'));
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(find.text('OTP code'), findsOneWidget);
    expect(find.text('Verify OTP'), findsOneWidget);
  });

  testWidgets('auth gate shows login when logged out', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthGate()));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
