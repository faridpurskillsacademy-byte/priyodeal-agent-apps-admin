import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:priyodeal_partner/models/models.dart';
import 'package:priyodeal_partner/screens/all_modules_screen.dart';
import 'package:priyodeal_partner/screens/auth_screens.dart';
import 'package:priyodeal_partner/services/api_service.dart';
import 'package:priyodeal_partner/services/auth_service.dart';
import 'package:priyodeal_partner/widgets/size_stock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    authLanguageNotifier.value = AppLanguage.bn;
    await ApiService.setToken(null);
  });

  test('AuthAccount account_type parsing (personal/business/legacy)', () {
    final personal = AuthAccount.fromJson({
      'name': 'A',
      'account_type': 'personal',
      'business_category': null,
    });
    expect(personal.isPersonal, isTrue);
    expect(personal.businessCategory, isNull);

    final business = AuthAccount.fromJson({
      'name': 'B',
      'account_type': 'business',
      'business_category': {
        'id': 3,
        'name_bn': 'গার্মেন্টস',
        'features': ['size'],
      },
    });
    expect(business.isBusiness, isTrue);
    expect(business.features, contains('size'));

    // Legacy accounts without the field stay business.
    expect(AuthAccount.fromJson({'name': 'C'}).isBusiness, isTrue);

    // Doctor login role: server account_type, role fallback, and
    // legacy display-code prefix all route to Doctor, never Merchant.
    expect(
      AuthAccount.fromJson({'name': 'D', 'account_type': 'doctor'}).isDoctor,
      isTrue,
    );
    expect(
      AuthAccount.fromJson({'name': 'E', 'role': 'doctor'}).isDoctor,
      isTrue,
    );
    expect(
      AuthAccount.fromJson({
        'name': 'F',
        'account_type': 'business',
        'merchant_id': 'PDD-001',
      }).isDoctor,
      isTrue,
    );
    expect(
      AuthAccount.fromJson({
        'name': 'G',
        'account_type': 'business',
        'merchant_id': 'Pdm0001',
      }).isBusiness,
      isTrue,
    );
  });

  test('register payload: personal sends no category/shop', () async {
    final bodies = <Map<String, dynamic>>[];
    ApiService.debugClient = MockClient((req) async {
      bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode({'success': true, 'message': 'Pending'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    await AuthService.register(
      name: 'Personal User',
      phone: '01712345678',
      email: 'p@example.com',
      password: 'secret1',
      accountType: 'personal',
    );
    expect(bodies.last['account_type'], 'personal');
    expect(bodies.last.containsKey('business_category_id'), isFalse);
    expect(bodies.last.containsKey('shop_name'), isFalse);

    await AuthService.register(
      name: 'Shop User',
      phone: '01712345678',
      email: 's@example.com',
      password: 'secret1',
      accountType: 'business',
      shopName: 'Shop',
      businessCategoryId: 3,
    );
    expect(bodies.last['account_type'], 'business');
    expect(bodies.last['business_category_id'], 3);
    expect(bodies.last['shop_name'], 'Shop');
  });

  test('size_stock parsing, ordering and label', () {
    final p = BusinessProduct(
      id: '1',
      name: 'শার্ট',
      stock: 17,
      buyPrice: 300,
      sellPrice: 500,
      sizeStock: BusinessProduct.parseSizeStock({
        'XXL': 2,
        'M': 10,
        'L': '5',
        'XL': 0,
      }),
    );
    expect(p.hasSizeStock, isTrue);
    expect(p.sizeStockTotal, 17);
    expect(p.orderedSizes, ['M', 'L', 'XL', 'XXL']);
    expect(formatSizeStock(p), contains('M:'));
    expect(BusinessProduct.parseSizeStock(null), isEmpty);
    expect(BusinessProduct.parseSizeStock('nope'), isEmpty);
  });

  testWidgets('register: personal hides shop + business category', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ApiService.debugClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'success': true,
          'business_categories': [
            {'id': 1, 'name_bn': 'মুদির দোকান', 'name_en': 'Grocery'},
            {'id': 3, 'name_bn': 'গার্মেন্টস', 'name_en': 'Garments'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    await tester.pumpAndSettle();

    // Default = business: shop name + category visible.
    expect(find.byKey(const ValueKey('register-shop')), findsOneWidget);
    expect(find.text('ব্যবসার ক্যাটাগরি'), findsWidgets);

    await tester.tap(
      find.byKey(const ValueKey('register-account-type-personal')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('register-shop')), findsNothing);
    expect(find.text('ব্যবসার ক্যাটাগরি'), findsNothing);
    expect(find.text('শুধু ব্যক্তিগত হিসাব-নিকাশের জন্য'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('register-account-type-business')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('register-shop')), findsOneWidget);
  });

  testWidgets('POS size picker: only in-stock sizes selectable', (
    tester,
  ) async {
    final p = BusinessProduct(
      id: '9',
      name: 'পাঞ্জাবি',
      stock: 15,
      buyPrice: 400,
      sellPrice: 700,
      sizeStock: const {'M': 10, 'L': 0, 'XL': 5, 'XXL': 0},
    );
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                picked = await showSizePickerDialog(context, p);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final lChip = tester.widget<ChoiceChip>(
      find.byKey(const ValueKey('pos-size-L')),
    );
    expect(lChip.onSelected, isNull); // out of stock -> disabled

    await tester.tap(find.byKey(const ValueKey('pos-size-XL')));
    await tester.pumpAndSettle();
    expect(picked, 'XL');
  });

  testWidgets('all modules: personal sees accounting only', (tester) async {
    ApiService.debugClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'success': true,
          'token': 't',
          'agent': {
            'id': 1,
            'name': 'Personal User',
            'mobile': '01712345678',
            'email': 'p@example.com',
            'account_type': 'personal',
            'business_category': null,
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final acc = await AuthService.login(
      identifier: '01712345678',
      password: 'secret1',
    );
    expect(acc.isPersonal, isTrue);
    expect(AuthService.isPersonalAccount, isTrue);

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

    // Hidden for personal:
    expect(find.text('নতুন বিক্রি (POS)'), findsNothing);
    expect(find.text('পণ্য ও স্টক'), findsNothing);
    expect(find.text('অনলাইন অর্ডার'), findsNothing);
    expect(find.text('কর্মচারী ও রোল'), findsNothing);
    // Visible personal accounting:
    expect(find.text('বাকি খাতা'), findsOneWidget);
    expect(find.text('দৈনিক ক্যাশ বই'), findsOneWidget);
    expect(find.text('ব্যাংক ও ফান্ড'), findsOneWidget);
  });
}
