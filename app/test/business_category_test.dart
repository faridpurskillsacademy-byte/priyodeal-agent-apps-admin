import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:priyodeal_partner/screens/all_modules_screen.dart';
import 'package:priyodeal_partner/screens/auth_screens.dart';
import 'package:priyodeal_partner/screens/profile_tab_screen.dart';
import 'package:priyodeal_partner/services/api_service.dart';
import 'package:priyodeal_partner/services/auth_service.dart';
import 'package:priyodeal_partner/services/business_category_service.dart';

import 'api_mock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ApiMock mock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    authLanguageNotifier.value = AppLanguage.en;
    mock = ApiMock();
    ApiService.debugClient = mock.client;
    await ApiService.setToken(null);
    await AuthService.logout();
  });

  test('fetch parses bare list, names, icon and feature shapes', () async {
    final categories = await BusinessCategoryService.fetch();
    expect(categories, hasLength(3));
    expect(categories.first.name(bn: false), 'Grocery');
    expect(categories.first.name(bn: true), 'মুদি দোকান');
    expect(categories.first.features, containsAll(['pos', 'inventory']));
    expect(categories[2].features, containsAll(['size', 'color']));
    // Map-shaped features: only true values count.
    expect(BusinessCategory.parseFeatures({'pos': true, 'quotation': false}), {
      'pos',
    });

    expect(BusinessCategory.parseFeatures('pos, stock'), {'pos', 'inventory'});
    expect(
      BusinessCategory.parseFeatures([
        {'key': 'pos_sale', 'enabled': true},
        {'key': 'quotation', 'enabled': false},
      ]),
      {'pos'},
    );
    // Gating: known list hides missing, empty/unknown shows all.
    expect(BusinessCategoryService.isTileVisible({'pos'}, ['pos']), isTrue);
    // Server-listed feature tile missing from the list -> hidden.
    expect(
      BusinessCategoryService.isTileVisible({'pos'}, ['inventory']),
      isFalse,
    );
    // Core tile the server never lists -> always visible.
    expect(
      BusinessCategoryService.isTileVisible({'pos'}, ['quotation']),
      isTrue,
    );
    expect(BusinessCategoryService.isTileVisible({}, ['quotation']), isTrue);
    expect(
      BusinessCategoryService.isTileVisible({'unknown_thing'}, ['quotation']),
      isTrue,
    );
  });

  test('register sends business_category_id; login/profile carry it', () async {
    await AuthService.register(
      name: 'Rabby Islam',
      phone: '01712345678',
      email: 'rabby@example.com',
      password: 'secret1',
      shopName: 'Rabby Shop',
      businessCategoryId: 2,
    );
    expect(mock.lastRegisterBody?['business_category_id'], 2);

    final acc = await AuthService.login(
      identifier: '01712345678',
      password: 'secret1',
    );
    expect(acc.businessCategoryId, 1);
    expect(acc.businessCategoryName(bn: false), 'Grocery');
    expect(acc.businessCategoryName(bn: true), 'মুদি দোকান');
    expect(acc.features, contains('weight'));

    // Change category via profile/update, then reload shows the new one.
    final updated = await AuthService.updateProfile(
      name: acc.name,
      phone: acc.phone,
      email: acc.email,
      shopName: acc.shopName,
      address: acc.address,
      businessCategoryId: 2,
    );
    expect(mock.lastProfileUpdateBody?['business_category_id'], 2);
    expect(updated.businessCategoryId, 2);
    expect(updated.businessCategoryName(bn: false), 'Pharmacy');
    expect(updated.features, contains('barcode'));
    expect(updated.features, isNot(contains('weight')));
    expect((await AuthService.currentAccount())?.businessCategoryId, 2);
  });

  testWidgets('register dropdown: required, EN/BN names, select', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Business category'), findsOneWidget);

    // Submit empty -> category required validation shows.
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Select your business category'), findsOneWidget);

    // Open dropdown, pick Pharmacy (EN name).
    await tester.ensureVisible(
      find.byKey(const ValueKey('business-category-dropdown')),
    );
    await tester.tap(find.byKey(const ValueKey('business-category-dropdown')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Grocery'), findsWidgets);
    await tester.tap(find.textContaining('Pharmacy').last);
    await tester.pumpAndSettle();

    // Switch to Bangla -> selected category shows Bangla name.
    await tester.ensureVisible(find.byKey(const ValueKey('lang-bn')));
    await tester.tap(find.byKey(const ValueKey('lang-bn')));
    await tester.pumpAndSettle();
    expect(find.text('ব্যবসার ক্যাটাগরি'), findsOneWidget);
    expect(find.textContaining('ফার্মেসি'), findsWidgets);
  });

  testWidgets('register dropdown: load error then retry succeeds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    mock.failBusinessCategoriesTimes = 1;

    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Could not load categories'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('business-category-retry')),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('business-category-retry')),
    );
    await tester.tap(find.byKey(const ValueKey('business-category-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Could not load categories'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('business-category-dropdown')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Grocery'), findsWidgets);
  });

  testWidgets('profile shows category, edit changes and reloads it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await AuthService.login(identifier: '01712345678', password: 'secret1');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileTabScreen(
            onSwitchOutlet: () {},
            onOpenQr: () {},
            onOpenStaffRoles: () {},
            onOpenAllModules: () {},
            onOpenNotes: () {},
            onOpenCashClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('profile-business-category')),
      findsOneWidget,
    );
    expect(find.textContaining('Grocery'), findsOneWidget);

    // Tap profile card -> edit dialog with category dropdown.
    await tester.tap(find.text('Test Shop').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('business-category-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pharmacy').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(mock.lastProfileUpdateBody?['business_category_id'], 2);
    expect(find.textContaining('Pharmacy'), findsOneWidget);
    expect(find.textContaining('Grocery'), findsNothing);
  });

  testWidgets('all-modules tiles gated by category features', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Category with only pos+inventory of the server-listed features.
    mock.agent['business_category'] = {
      'id': 1,
      'name_bn': 'মুদি দোকান',
      'name_en': 'Grocery',
      'slug': 'grocery',
      'icon': '🛒',
      'features': ['pos', 'inventory', 'weight'],
    };
    await AuthService.login(identifier: '01712345678', password: 'secret1');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AllModulesScreen(
            onOpenPosSale: () {},
            onOpenPurchase: () {},
            onOpenOrders: () {},
            onOpenQuotation: () {},
            onOpenStock: () {},
            onOpenParties: () {},
            onOpenGroupTagada: () {},
            onOpenExpense: () {},
            onOpenCashClose: () {},
            onOpenReports: () {},
            onOpenAccounts: () {},
            onOpenStaffRoles: () {},
            onOpenNotes: () {},
            onOpenQr: () {},
            onOpenCashBook: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('নতুন বিক্রি (POS)'), findsOneWidget);
    // Core tiles the server never lists stay visible.
    expect(find.text('বাকি খাতা'), findsOneWidget);
    expect(find.text('কোটেশন'), findsOneWidget);
    // Server-listed feature tiles missing from the list -> hidden.
    expect(find.text('দৈনিক ক্যাশ বই'), findsNothing);
    expect(find.text('কর্মচারী ও রোল'), findsNothing);
  });
}
