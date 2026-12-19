import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:priyodeal_partner/main.dart';
import 'package:priyodeal_partner/services/api_service.dart';

import 'api_mock.dart';
import 'package:priyodeal_partner/services/finance_service.dart';
import 'package:priyodeal_partner/screens/party_history_screen.dart';
import 'package:priyodeal_partner/screens/cash_book_screen.dart';
import 'package:priyodeal_partner/screens/cash_closing_screen.dart';
import 'package:priyodeal_partner/screens/financial_statement_screen.dart';
import 'package:priyodeal_partner/screens/transfer_screen.dart';
import 'package:priyodeal_partner/screens/add_account_screen.dart';
import 'package:priyodeal_partner/screens/voice_quick_entry_screen.dart';
import 'package:priyodeal_partner/screens/return_screen.dart';
import 'package:priyodeal_partner/screens/inventory_screen.dart';
import 'package:priyodeal_partner/screens/purchase_screen.dart';
import 'package:priyodeal_partner/screens/supplier_catalog_screen.dart';
import 'package:priyodeal_partner/screens/shop_expense_screen.dart';
import 'package:priyodeal_partner/screens/pos_tab_screen.dart';

void main() {
  testWidgets('PriyoDeal Partner core tabs, 3-col separated grid, challan voucher, & 3-col POS test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'priyodeal_api_token_v1': 'test-token',
    });
    ApiService.debugClient = ApiMock().client;
    await ApiService.setToken('test-token');
    await PartnerFinanceService.init();
    await PartnerFinanceService.refresh();

    // Unit-test smart database prefix search & type-based unit selection
    final oilHits = PartnerFinanceService.searchCatalogTemplates('ত');
    expect(oilHits.any((e) => e.name.contains('তেল')), isTrue);
    expect(PartnerFinanceService.defaultUnitForCategory('তেল ও ঘি'), 'লিটার');
    expect(PartnerFinanceService.defaultUnitForCategory('চাল ও ডাল'), 'কেজি');

    // Verify monthlyIncome (cash receipts) and monthlySales (billed sales) are strictly distinct
    expect(PartnerFinanceService.monthlyIncome, isNot(equals(PartnerFinanceService.monthlySales)));

    await tester.pumpWidget(const PriyoDealPartnerApp());
    await tester.pumpAndSettle();

    // 1. Verify Header & 4 Bottom Navigation Tabs
    expect(find.text('PriyoDeal '), findsOneWidget);
    expect(find.text('Partner'), findsOneWidget);
    expect(find.text('হোম'), findsOneWidget);
    expect(find.text('POS'), findsOneWidget);
    expect(find.text('অনলাইন'), findsOneWidget);
    expect(find.text('প্রোফাইল'), findsOneWidget);

    // 2. Verify Home Balance Card + Flat 3-col Quick Actions Grid + Drag-to-Reorder Sheet
    expect(find.text('মোট ব্যালেন্স'), findsOneWidget);
    expect(find.text('মোট বিক্রি'), findsOneWidget);
    expect(find.text('দেনা-পাওনা'), findsOneWidget);
    expect(find.text('কুইক একশনস'), findsOneWidget);
    expect(find.byIcon(Icons.swap_vert_rounded), findsOneWidget);
    expect(find.text('সদস্য লিস্ট'), findsOneWidget);
    expect(find.text('কাস্টমার পাওনা'), findsNothing);
    expect(find.text('সাপ্লায়ার দেনা'), findsNothing);
    expect(find.text('পণ্য ক্রয়'), findsOneWidget);

    // Tap সদস্য লিস্ট -> verify 3 tabs (কাস্টমার, সাপ্লায়ার, কর্মচারী)
    await tester.ensureVisible(find.text('সদস্য লিস্ট'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('সদস্য লিস্ট'));
    await tester.pumpAndSettle();
    expect(find.textContaining('কাস্টমার ('), findsOneWidget);
    expect(find.textContaining('সাপ্লায়ার ('), findsOneWidget);
    expect(find.textContaining('কর্মচারী ('), findsOneWidget);
    await tester.tap(find.textContaining('কর্মচারী ('));
    await tester.pumpAndSettle();
    expect(find.text('নতুন কর্মচারী'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('মোট ব্যালেন্স'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('দোকান খরচ'), findsOneWidget);
    expect(find.text('দৈনিক লেনদেন'), findsOneWidget);
    expect(find.text('ক্যাশবক্স মিলাই'), findsOneWidget);

    // Old category filter tabs & multi-part headers removed
    expect(find.text('সব দেখুন'), findsNothing);
    expect(find.text('কাস্টমার (Customer)'), findsNothing);
    expect(find.text('সাপ্লায়ার (Supplier)'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('ফান্ড ট্রান্সফার'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ব্যবসার নোট'), findsOneWidget);
    expect(find.text('ফান্ড ট্রান্সফার'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('মোট ব্যালেন্স'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );

    // Open Quick Actions Reorder bottom sheet & verify controls
    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('কুইক অ্যাকশন সাজান'), findsOneWidget);
    expect(find.text('সাজাতে যেকোনো সারি চেপে ধরে টেনে নিন'), findsOneWidget);
    expect(find.text('সংরক্ষণ করুন'), findsOneWidget);
    await tester.tap(find.text('সংরক্ষণ করুন'));
    await tester.pumpAndSettle();

    final gridView = tester.widget<GridView>(find.byType(GridView).first);
    final delegate = gridView.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);

    expect(
      PartnerFinanceService.formatTaka(PartnerFinanceService.monthlyIncome),
      isNot(equals(PartnerFinanceService.formatTaka(PartnerFinanceService.monthlySales))),
    );

    // Verify tapping আয় opens Income statement (NOT Sales statement)
    await tester.tap(find.text('আয়'));
    await tester.pumpAndSettle();
    expect(find.text('মাসিক আয় বিবরণী'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Verify tapping মোট বিক্রি opens Sales statement
    await tester.tap(find.text('মোট বিক্রি'));
    await tester.pumpAndSettle();
    expect(find.text('মোট বিক্রি ও বিল'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 3. Tap Cash pill -> Dedicated Cash History Interface (only Cash tx, analytics & date filters)
    await tester.tap(find.text('ক্যাশ'));
    await tester.pumpAndSettle();
    expect(find.text('ক্যাশ (হাতে নগদ) হিস্ট্রি'), findsOneWidget);
    expect(find.text('শুরুর ব্যালেন্স'), findsOneWidget);
    expect(find.text('আবুল কাশেম (নগদ বিক্রয়)'), findsOneWidget);
    expect(find.text('মেসার্স আল-আমিন ট্রেডার্স'), findsNothing);

    await tester.tap(find.text('আজ'));
    await tester.pumpAndSettle();
    expect(find.text('এই মাস'), findsOneWidget);
    expect(find.text('তারিখ ফিল্টার'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // 4. Tap Bank pill -> Dedicated Bank History Interface (only Bank tx)
    await tester.tap(find.text('ব্যাংক'));
    await tester.pumpAndSettle();
    expect(find.text('ব্যাংক হিসাব ও হিস্ট্রি'), findsOneWidget);
    expect(find.text('মেসার্স আল-আমিন ট্রেডার্স'), findsOneWidget);
    expect(find.text('আবুল কাশেম (নগদ বিক্রয়)'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // 5. Switch to 3-Column POS Tab & verify collapsible category dropdown above search + Clean Checkout + Clean Invoice
    await tester.tap(find.text('POS'));
    await tester.pumpAndSettle();
    expect(find.text('বিক্রি'), findsOneWidget);
    expect(find.text('ক্যাটাগরি:'), findsOneWidget);
    await tester.tap(find.text('ক্যাটাগরি:'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('সব').last);
    await tester.pumpAndSettle();

    final firstInStock = PartnerFinanceService.products.firstWhere((p) => p.stock > 0);
    await tester.tap(find.text(firstInStock.name));
    await tester.pumpAndSettle();

    expect(find.text('কার্ট'), findsOneWidget);
    expect(find.text('১টি পণ্য'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_circle));
    await tester.pumpAndSettle();
    expect(find.text('২টি পণ্য'), findsOneWidget);

    // Open full-page 2-step POS Checkout
    await tester.tap(find.text('কার্ট'));
    await tester.pumpAndSettle();
    expect(find.text('কার্টের পণ্য তালিকা'), findsOneWidget);
    expect(find.text('পরবর্তী ধাপ: ক্রেতা ও পেমেন্ট →'), findsOneWidget);

    await tester.tap(find.text('পরবর্তী ধাপ: ক্রেতা ও পেমেন্ট →'));
    await tester.pumpAndSettle();
    expect(find.text('ক্রেতা ও বিল চেকআউট'), findsOneWidget);
    expect(find.text('বিক্রয়ের ধরন'), findsNothing);

    // Tap customer search bar -> opens full-screen customer search + phonebook picker
    await tester.tap(find.text('সাধারণ ক্রেতা'));
    await tester.pumpAndSettle();
    expect(find.text('ফোনবুক থেকে যুক্ত'), findsOneWidget);
    expect(find.text('নতুন কাস্টমার'), findsOneWidget);
    await tester.tap(find.text('সাধারণ ক্রেতা'));
    await tester.pumpAndSettle();
    expect(find.text('ক্রেতা ও বিল চেকআউট'), findsOneWidget);

    final discSwitch = find.text('ডিসকাউন্ট');
    expect(discSwitch, findsOneWidget);
    await tester.ensureVisible(discSwitch);
    await tester.pumpAndSettle();
    await tester.tap(discSwitch);
    await tester.pumpAndSettle();
    expect(find.text('৳'), findsOneWidget);
    expect(find.text('%'), findsOneWidget);

    // Delivery charge input hidden while switch is OFF, shown when toggled ON
    expect(find.text('ডেলিভারি চার্জ (৳)'), findsNothing);
    final delSwitch = find.text('ডেলিভারি চার্জ');
    await tester.ensureVisible(delSwitch);
    await tester.tap(delSwitch);
    await tester.pumpAndSettle();
    expect(find.text('ডেলিভারি চার্জ (৳)'), findsOneWidget);

    // Complete sale -> confirm dialog -> verify Clean Minimalist Invoice Screen (No Part 1/2/3 clutter; Share, PDF, Print buttons)
    final completeBtn = find.text('বিক্রি সম্পন্ন করুন ও রসিদ দেখুন ✓');
    await tester.ensureVisible(completeBtn);
    await tester.tap(completeBtn);
    await tester.pumpAndSettle();
    expect(find.text('বিক্রি নিশ্চিত করুন'), findsOneWidget);
    await tester.tap(find.text('হ্যাঁ, নিশ্চিত'));
    await tester.pumpAndSettle();

    expect(find.text('ইনভয়েস'), findsWidgets);
    expect(find.text('ক্রম'), findsOneWidget);
    expect(find.text('পণ্যের নাম'), findsOneWidget);
    expect(find.text('মোট বিল'), findsOneWidget);
    expect(find.text('শেয়ার'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('প্রিন্ট'), findsOneWidget);
    expect(find.text('পার্ট ১: পণ্যের বিল ও মোট মূল্য'), findsNothing);
    expect(find.text('পার্ট ২: পেমেন্ট ও এই বিলের বাকি'), findsNothing);
    expect(find.text('পার্ট ৩: পূর্বের পাওনা ও সর্বমোট পাওনা'), findsNothing);
    expect(find.text('চালান'), findsNothing);

    // Verify dynamic paper size menu (অটো / অর্ধেক A4 / A4)
    expect(find.text('অটো (মাপমতো)'), findsOneWidget);
    await tester.tap(find.text('অটো (মাপমতো)'));
    await tester.pumpAndSettle();
    expect(find.text('অর্ধেক A4 (A5)'), findsWidgets);
    await tester.tap(find.text('A4').last);
    await tester.pumpAndSettle();
    expect(find.text('A4'), findsOneWidget);

    final shareBtn = find.byTooltip('রসিদ শেয়ার করুন');
    await tester.tap(shareBtn);
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('SMS পাঠান'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    // 6. Verify Online & Profile Tabs + Dark Theme toggle
    await tester.tap(find.text('অনলাইন'));
    await tester.pumpAndSettle();
    expect(find.text('প্রিয়ডিল অনলাইন বিক্রয়'), findsOneWidget);

    await tester.tap(find.text('প্রোফাইল'));
    await tester.pumpAndSettle();
    expect(find.text('Dark theme mode'), findsOneWidget);
    expect(find.text('ব্যবসার নোট ও কোটেশন'), findsNothing);

    expect(themeNotifier.value, ThemeMode.light);
    await tester.tap(find.byTooltip('থিম পরিবর্তন'));
    await tester.pumpAndSettle();
    expect(themeNotifier.value, ThemeMode.dark);
    themeNotifier.value = ThemeMode.light;
  });

  testWidgets('TallyKhata party history, cash book filter, cash closing direct note input, report totals, transfer, add account & voice quick entry test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'priyodeal_api_token_v1': 'test-token',
    });
    ApiService.debugClient = ApiMock().client;
    await ApiService.setToken('test-token');
    await PartnerFinanceService.init();
    await PartnerFinanceService.refresh();

    // 1. TallyKhata-style Individual Party History & Entry Screen
    final cust = PartnerFinanceService.parties.firstWhere((p) => p.type == 'customer');
    final initialDue = cust.dueBalance;
    await tester.pumpWidget(MaterialApp(home: PartyHistoryScreen(party: cust)));
    await tester.pumpAndSettle();
    expect(find.text(cust.name), findsOneWidget);
    expect(find.text('রিপোর্ট'), findsOneWidget);
    expect(find.text('বিবরণ'), findsOneWidget);
    expect(find.text('SMS-মেসেজ'), findsOneWidget);
    expect(find.text('নিশ্চিত'), findsOneWidget);

    final dilamField = find.widgetWithText(TextField, 'দিলাম/বেচা');
    await tester.enterText(dilamField, '500');
    await tester.pumpAndSettle();
    await tester.tap(find.text('নিশ্চিত'));
    await tester.pumpAndSettle();
    // Party credit has no API endpoint yet: pending, due unchanged.
    expect(cust.dueBalance, initialDue);

    // 2. Daily Transactions (দৈনিক লেনদেন) Category Filter, Date Range, PDF & Tap-to-Filter
    await tester.pumpWidget(const MaterialApp(home: CashBookScreen()));
    await tester.pumpAndSettle();
    expect(find.text('দৈনিক লেনদেন'), findsOneWidget);
    expect(find.text('সব ক্যাটাগরি'), findsOneWidget);
    expect(find.text('তারিখ বাছুন'), findsOneWidget);
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.download_rounded));
    await tester.pumpAndSettle();
    expect(find.text('PDF ডাউনলোড'), findsOneWidget);
    expect(find.text('Excel ডাউনলোড'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.north_east_rounded), findsWidgets);
    expect(find.byIcon(Icons.south_west_rounded), findsWidgets);

    await tester.tap(find.text('মোট নগদ প্রাপ্তি (+)'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.south_west_rounded), findsWidgets);
    expect(find.byIcon(Icons.north_east_rounded), findsNothing);

    await tester.tap(find.text('মোট নগদ প্রদান (-)'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.north_east_rounded), findsWidgets);
    expect(find.byIcon(Icons.south_west_rounded), findsNothing);

    // 3. Dedicated Interactive Cash Closing Screen with Direct Note Count EditText
    await tester.pumpWidget(const MaterialApp(home: CashClosingScreen()));
    await tester.pumpAndSettle();
    expect(find.text('ক্যাশবক্স মিলাই (দৈনিক ক্লোজিং)'), findsOneWidget);
    expect(find.text('খাতার হিসাব সারসংক্ষেপ'), findsOneWidget);
    expect(find.text('ক্যাশবক্সে কত আছে'), findsOneWidget);
    expect(find.text('মালিক কত নিলো (উত্তোলন)'), findsOneWidget);

    // Toggle Note Calculator and enter 100 into first note EditText (৳ ১,০০০ × 100 = ৳ ১,০০,০০০)
    await tester.tap(find.text('নোট গণনা করুন'));
    await tester.pumpAndSettle();
    final denomFields = find.widgetWithText(TextField, '০');
    expect(denomFields, findsWidgets);
    await tester.enterText(denomFields.first, '100');
    await tester.pumpAndSettle();
    expect(find.text('৳ ১,০০,০০০'), findsWidgets);

    // 4. Financial Statement (লাভ-লোকসান ও ভ্যাট) Separate Totals & Month + Date Filter
    await tester.pumpWidget(const MaterialApp(home: FinancialStatementScreen()));
    await tester.pumpAndSettle();
    expect(find.text('সর্বমোট অ্যাকাউন্ট ব্যালেন্স'), findsOneWidget);
    expect(find.text('সর্বমোট নিট ERP ও কর হিসাব'), findsOneWidget);
    expect(find.text('ব্যবসার সর্বমোট সমন্বিত স্থিতি'), findsOneWidget);
    expect(find.text('এই মাস'), findsOneWidget);
    expect(find.text('তারিখ ফিল্টার'), findsOneWidget);

    // 5. Screenshot 1 Transfer Screen & Screenshot 2 Add Bank/MFS Account Screen
    await tester.pumpWidget(const MaterialApp(home: AddTransferScreen()));
    await tester.pumpAndSettle();
    expect(find.text('ট্রান্সফার যোগ করুন'), findsOneWidget);
    expect(find.text('জমা দিন'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: AddAccountScreen()));
    await tester.pumpAndSettle();
    expect(find.text('ব্যাংক ম্যানেজমেন্ট'), findsOneWidget);
    expect(find.text('সংরক্ষণ করুন'), findsOneWidget);

    // 6. Voice & Quick Entry Screen (functional & without Quotation)
    await tester.pumpWidget(const MaterialApp(home: VoiceQuickEntryScreen()));
    await tester.pumpAndSettle();
    expect(find.text('দ্রুত এন্ট্রি (কীবোর্ড মাইক/লেখা)'), findsOneWidget);
    expect(find.text('কোটেশন'), findsNothing);
    await tester.tap(find.text('বিক্রি (নগদ)'));
    await tester.pumpAndSettle();
    final saveVoiceBtn = find.text('দ্রুত এন্ট্রি সেভ করুন');
    await tester.ensureVisible(saveVoiceBtn);
    await tester.tap(saveVoiceBtn);
    await tester.pumpAndSettle();
  });

  testWidgets('Sale/Purchase Return screens (full, manual exchange, reasons, search, date filter) & Inventory photo capture UI test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'priyodeal_api_token_v1': 'test-token',
    });
    ApiService.debugClient = ApiMock().client;
    await ApiService.setToken('test-token');
    await PartnerFinanceService.init();
    await PartnerFinanceService.refresh();

    final firstProd = PartnerFinanceService.products.first;
    final startStock = firstProd.stock;

    // 1. Customer Sale Return (বিক্রয় ফেরত -> full interactive detail page with dropdowns)
    await tester.pumpWidget(const MaterialApp(home: ReturnScreen(isPurchaseReturn: false)));
    await tester.pumpAndSettle();
    expect(find.text('বিক্রয় ফেরত'), findsOneWidget);
    expect(find.text('আজ'), findsOneWidget);
    expect(find.text('এই মাস'), findsOneWidget);
    expect(find.text('তারিখ ফিল্টার'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'ক্রেতার নাম, মোবাইল বা ভাউচার খুঁজুন...'), findsOneWidget);

    await tester.tap(find.text(firstProd.name).first);
    await tester.pumpAndSettle();
    expect(find.text('বিক্রয় ফেরত নিশ্চিত করুন'), findsOneWidget);
    expect(find.text('সম্পূর্ণ ফেরত'), findsOneWidget);
    expect(find.text('বদল / এক্সচেঞ্জ'), findsOneWidget);
    expect(find.text('ভুল অর্ডার'), findsOneWidget);

    // Switch to বদল / এক্সচেঞ্জ and submit
    await tester.tap(find.text('বদল / এক্সচেঞ্জ'));
    await tester.pumpAndSettle();
    expect(find.text('বদলে দেওয়া পণ্য'), findsOneWidget);
    final confirmExBtn = find.text('বদল / ম্যানুয়াল ফেরত নিশ্চিত করুন');
    await tester.ensureVisible(confirmExBtn);
    await tester.tap(confirmExBtn);
    await tester.pumpAndSettle();
    // Return has no API endpoint yet: pending, nothing fake-saved.
    expect(PartnerFinanceService.transactions.any((t) => t.id.startsWith('RET-EX-')), isFalse);

    // 2. Supplier Purchase Return (ক্রয় ফেরত -> full interactive detail page)
    await tester.pumpWidget(const MaterialApp(home: ReturnScreen(isPurchaseReturn: true)));
    await tester.pumpAndSettle();
    expect(find.text('ক্রয় ফেরত'), findsOneWidget);
    await tester.tap(find.text(firstProd.name).first);
    await tester.pumpAndSettle();
    expect(find.text('ক্রয় ফেরত নিশ্চিত করুন'), findsOneWidget);
    final confirmFullPurBtn = find.textContaining('সম্পূর্ণ ফেরত নিশ্চিত করুন');
    await tester.ensureVisible(confirmFullPurBtn);
    await tester.tap(confirmFullPurBtn);
    await tester.pumpAndSettle();
    expect(PartnerFinanceService.transactions.any((t) => t.id.startsWith('RET-PUR-')), isFalse);
    expect(firstProd.stock, startStock); // returns pending API: stock untouched

    // 2B. Supplier Catalog -> Full interactive Add Supplier Product page with centered Camera/Gallery photo picker
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: const SupplierCatalogScreen(supplier: null, initialCart: {})));
    await tester.pumpAndSettle();
    await tester.tap(find.text('নতুন পণ্য'));
    await tester.pumpAndSettle();
    expect(find.text('নতুন পণ্য'), findsOneWidget);
    expect(find.text('পণ্য সেভ করুন'), findsOneWidget);
    expect(find.text('ছবি যুক্ত করুন'), findsWidgets);
    await tester.tap(find.text('ছবি যুক্ত করুন').first);
    await tester.pumpAndSettle();
    expect(find.text('পণ্যের ছবি যুক্ত করুন'), findsOneWidget);
    expect(find.text('ছবি তুলুন'), findsOneWidget);
    expect(find.text('গ্যালারি'), findsOneWidget);
    Navigator.of(tester.element(find.text('ছবি তুলুন'))).pop();
    await tester.pumpAndSettle();

    // 3. Inventory Screen Top 2 Tabs + Full-Screen Stock Transfer + Full-Screen Add Product (Camera/Gallery)
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: const BusinessInventoryScreen()));
    await tester.pumpAndSettle();
    expect(find.text('টোটাল পণ্য'), findsOneWidget);
    expect(find.text('মোট পণ্যের মূল্য'), findsOneWidget);
    await tester.tap(find.text('মোট পণ্যের মূল্য'));
    await tester.pumpAndSettle();
    expect(find.textContaining('সম্ভাব্য লাভ:'), findsOneWidget);

    await tester.tap(find.byTooltip('শাখা ট্রান্সফার'));
    await tester.pumpAndSettle();
    expect(find.text('পণ্য ট্রান্সফার'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.tap(find.text('নতুন পণ্য'));
    await tester.pumpAndSettle();
    expect(find.text('নতুন পণ্য যোগ করুন'), findsOneWidget);
    await tester.tap(find.text('ছবি যুক্ত করুন').first);
    await tester.pumpAndSettle();
    expect(find.text('পণ্যের ছবি যুক্ত করুন'), findsOneWidget);
    expect(find.text('ছবি তুলুন'), findsOneWidget);
    expect(find.text('গ্যালারি'), findsOneWidget);
    Navigator.of(tester.element(find.text('ছবি তুলুন'))).pop();
    await tester.pumpAndSettle();

    // 3B. Full-Screen Shop Expense Page (খরচ যোগ করুন) with conditional Bank/MFS Account Picker & exact balance deduction
    final bankAcc = PartnerFinanceService.accounts.firstWhere((a) => a.type == 'bank');
    final bankStartBal = bankAcc.balance;
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: const ShopExpenseScreen()));
    await tester.pumpAndSettle();
    expect(find.text('খরচ যোগ করুন'), findsOneWidget);
    expect(find.text('ব্যাংকের নাম'), findsNothing); // Hidden when ক্যাশ is selected

    // Enter 500 amount and switch provider to ব্যাংক
    await tester.enterText(find.byType(TextField).first, '500');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ব্যাংক'));
    await tester.pumpAndSettle();
    expect(find.text('ব্যাংকের নাম'), findsWidgets);

    // Tap ব্যাংকের নাম -> opens ব্যাংক অ্যাকাউন্ট নির্বাচন করুন modal & select bank account
    await tester.tap(find.text('ব্যাংকের নাম').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('ব্যাংক অ্যাকাউন্ট'), findsOneWidget);
    expect(find.text('ব্যাংক যোগ করুন'), findsOneWidget);
    await tester.tap(find.text('নাম: ${bankAcc.name}'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('জমা দিন'));
    await tester.pumpAndSettle();
    // Accounts are re-derived from API cashbook after refresh.
    expect(PartnerFinanceService.bankBalance, bankStartBal - 500);

    // 4. Supplier Purchase (Step 0 Supplier List -> Manual Mode) -> Directly adds/updates product in নতুন বিক্রয় (POS)
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: const PurchaseScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('সাপ্লায়ার তালিকা'), findsOneWidget);
    await tester.tap(find.text('ম্যানুয়াল / নিজে লিখুন →'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'কী কী পণ্য নিচ্ছেন লিখুন (যেমন: মসুর ডাল, তেল)'),
      'দেশি মসুর ডাল',
    );
    await tester.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'পরিমাণ *'),
      '10',
    );
    await tester.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'ক্রয় দর (৳) *'),
      '120',
    );
    await tester.tap(find.text('+ যোগ'));
    await tester.pumpAndSettle();
    final savePurBtn = find.text('ক্রয় সংরক্ষণ ও স্টক আপডেট করুন ✓');
    await tester.ensureVisible(savePurBtn);
    await tester.tap(savePurBtn);
    await tester.pumpAndSettle();

    expect(
      PartnerFinanceService.products.any((p) => p.name == 'দেশি মসুর ডাল' && p.stock == 10 && p.sellPrice > 120),
      isTrue,
    );

    // Immediately verify purchased product appears inside নতুন বিক্রয় (POS)
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PosTabScreen(onSaleCompleted: () {}))));
    await tester.pumpAndSettle();
    expect(find.text('দেশি মসুর ডাল'), findsOneWidget);
  });
}
