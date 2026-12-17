import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:priyodeal_partner/models/models.dart';
import 'package:priyodeal_partner/screens/invoice_settings_screen.dart';
import 'package:priyodeal_partner/services/api_service.dart';
import 'package:priyodeal_partner/services/finance_service.dart';
import 'package:priyodeal_partner/widgets/barcode_painter.dart';

import 'api_mock.dart';

void main() {
  late ApiMock mock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'priyodeal_api_token_v1': 'test-token',
    });
    mock = ApiMock();
    ApiService.debugClient = mock.client;
    await ApiService.setToken('test-token');
    PartnerFinanceService.clear();
    await PartnerFinanceService.refresh();
  });

  test('cancelled orders excluded from sales; online only real online', () {
    // Dashboard monthly_sales=8000 wins; cancelled 99999 never counts.
    expect(PartnerFinanceService.monthlySales, 8000);
    expect(
      PartnerFinanceService.activeInvoices.any((i) => i.invoiceNo == 'INV-12'),
      isFalse,
    );
    expect(PartnerFinanceService.onlineOrders.length, 1);
    expect(PartnerFinanceService.onlineOrders.first.orderId, 'ON-13');
    // Settlement = completed online only (1800), POS excluded.
    expect(PartnerFinanceService.priyodealSettlementGross, 1800);
    expect(PartnerFinanceService.priyodealSettlementCommission, 0);
  });

  test('monthly figures use monthly dashboard keys, not all-time', () {
    expect(PartnerFinanceService.monthlyIncome, 7500);
    expect(PartnerFinanceService.monthlyExpenses, 300);
  });

  test('COGS + category totals are real (no % splits)', () {
    final invs = PartnerFinanceService.activeInvoices;
    // INV-11: 2x172, ON-13: 1x1650.
    expect(PartnerFinanceService.cogsFor(invs), 2 * 172 + 1650);
    final incomeCats = PartnerFinanceService.categoryTotals(
      PartnerFinanceService.transactions.where(
        (t) => t.type == TransactionType.cashIn,
      ),
    );
    expect(incomeCats['পণ্য বিক্রয় (নগদ)'], 1000);
    expect(incomeCats['বাকি আদায়'], 6500);
  });

  test('accounts from API: bank/MFS balances not zero', () {
    expect(PartnerFinanceService.bankBalance, 6500);
    expect(PartnerFinanceService.mfsBalance, 1200);
    expect(PartnerFinanceService.accounts.length, 3);
  });

  test('settings: support + store url from API', () {
    expect(PartnerFinanceService.supportWhatsapp, '01712345678');
    expect(PartnerFinanceService.supportEmail, contains('@'));
    expect(PartnerFinanceService.storeUrl, contains('priyodeal.example'));
    expect(PartnerFinanceService.storeOnline, isTrue);
  });

  test('due payment via parties/payment reduces due', () async {
    final before = PartnerFinanceService.parties
        .firstWhere((p) => p.id == '1')
        .dueBalance;
    expect(before, 2000);
    final ok = await PartnerFinanceService.recordDuePayment(
      partyId: '1',
      amount: 500,
      accountType: 'mfs',
    );
    expect(ok, isTrue);
    expect(mock.lastPartyPaymentBody?['amount'], 500);
    expect(mock.lastPartyPaymentBody?['payment_method'], 'mfs');
    final after = PartnerFinanceService.parties
        .firstWhere((p) => p.id == '1')
        .dueBalance;
    expect(after, 1500);
  });

  test('expense sends income/expense type, date, account, category', () async {
    final ok = await PartnerFinanceService.addExpense(
      title: 'বিদ্যুৎ বিল',
      amount: 450,
      accountType: 'bank',
      accountId: '2',
      note: 'মে মাস',
      date: DateTime(2026, 12, 1),
      category: 'বিদ্যুৎ বিল',
    );
    expect(ok, isTrue);
    expect(mock.lastCashbookBody?['type'], 'expense');
    expect(mock.lastCashbookBody?['date'], '2026-12-01');
    expect(mock.lastCashbookBody?['account_type'], 'bank');
    expect(mock.lastCashbookBody?['account_id'], 2);
    expect(mock.lastCashbookBody?['category'], 'বিদ্যুৎ বিল');
  });

  test('cashbook update/delete via API', () async {
    final tx = PartnerFinanceService.transactions.firstWhere(
      (t) => t.category == 'দোকান ভাড়া',
    );
    expect(
      await PartnerFinanceService.updateExpenseTransaction(
        txId: tx.id,
        title: 'দোকান ভাড়া',
        newAmount: 350,
        newAccountType: 'cash',
        note: '',
        category: 'দোকান ভাড়া',
      ),
      isTrue,
    );
    expect(
      PartnerFinanceService.transactions
          .firstWhere((t) => t.id == tx.id)
          .amount,
      350,
    );
    expect(await PartnerFinanceService.deleteExpenseTransaction(tx.id), isTrue);
    expect(
      PartnerFinanceService.transactions.any((t) => t.id == tx.id),
      isFalse,
    );
  });

  test('POS sale: custom price, delivery, VAT, mfs, idempotency, no '
      'placeholder phone', () async {
    final ordersBefore = mock.orders.length;
    final inv = await PartnerFinanceService.addSale(
      customerName: 'সাধারণ ক্রেতা',
      customerPhone: '017XXXXXXXX',
      items: [
        {'id': '1', 'name': 'তেল', 'price': 200.0, 'qty': 1.0, 'unit': 'লিটার'},
      ],
      subtotal: 200,
      deliveryCharge: 60,
      vatAmount: 10,
      total: 270,
      paidAmount: 270,
      dueAmount: 0,
      paymentMethod: 'মোবাইল ব্যাংকিং',
      accountType: 'mfs',
      idempotencyKey: 'test-key-1',
    );
    expect(inv.total, 270);
    expect(inv.customerPhone, '');
    expect(mock.lastOrderBody?['payment_method'], 'mfs');
    expect(mock.lastOrderBody?['delivery_charge'], 60);
    expect(mock.lastOrderBody?['vat_amount'], 10);
    expect(mock.lastOrderBody?['customer_mobile'], '');
    final sentItems = mock.lastOrderBody?['items'] as List;
    expect((sentItems.first as Map)['price'], 200);
    // Retry with same key: no duplicate order.
    await PartnerFinanceService.addSale(
      customerName: 'সাধারণ ক্রেতা',
      customerPhone: '',
      items: [
        {'id': '1', 'name': 'তেল', 'price': 200.0, 'qty': 1.0, 'unit': 'লিটার'},
      ],
      subtotal: 200,
      deliveryCharge: 60,
      vatAmount: 10,
      total: 270,
      paidAmount: 270,
      dueAmount: 0,
      paymentMethod: 'মোবাইল ব্যাংকিং',
      accountType: 'mfs',
      idempotencyKey: 'test-key-1',
    );
    expect(mock.orders.length, ordersBefore + 1);
  });

  test('direct amount sale records real cashbook income', () async {
    final inv = await PartnerFinanceService.addSale(
      customerName: 'সাধারণ ক্রেতা',
      customerPhone: '',
      items: const [],
      subtotal: 500,
      total: 500,
      paidAmount: 500,
      dueAmount: 0,
      paymentMethod: 'ক্যাশ',
    );
    expect(inv.items, isNotEmpty);
    expect(inv.total, 500);
    expect(mock.lastCashbookBody?['type'], 'income');
    expect(mock.lastCashbookBody?['amount'], 500);
  });

  test('staff edit uses staff/update, no duplicate', () async {
    final countBefore = PartnerFinanceService.staffMembers.length;
    final ok = await PartnerFinanceService.updateStaffMember(
      staffId: '1',
      name: 'কামরুল হাসান (আপডেট)',
      role: 'Manager',
      permissionsSummary: 'POS',
      phone: '01712345678',
      salary: 15000,
    );
    expect(ok, isTrue);
    expect(PartnerFinanceService.staffMembers.length, countBefore);
    expect(PartnerFinanceService.staffMembers.first.name, contains('আপডেট'));
    expect(PartnerFinanceService.staffMembers.first.salary, 15000);
  });

  test('return posts to returns API', () async {
    final ok = await PartnerFinanceService.recordSaleReturn(
      partyId: '1',
      partyName: 'আবুল কাশেম',
      productId: '1',
      qty: 1,
      rate: 185,
      isExchange: false,
      reason: 'নষ্ট পণ্য',
      adjustmentMode: 'cash',
    );
    expect(ok, isTrue);
    expect(mock.lastReturnBody?['type'], 'sale');
    expect(mock.lastReturnBody?['amount'], 185);
    expect(PartnerFinanceService.returns, isNotEmpty);
  });

  test('categories CRUD by type; product categories unpolluted', () async {
    expect(PartnerFinanceService.expenseCategoryNames, contains('দোকান ভাড়া'));
    expect(PartnerFinanceService.categories, isNot(contains('দোকান ভাড়া')));
    expect(
      await PartnerFinanceService.addCategory('জেনারেটর তেল', type: 'expense'),
      isTrue,
    );
    expect(
      PartnerFinanceService.expenseCategoryNames,
      contains('জেনারেটর তেল'),
    );
    final rec = PartnerFinanceService.categoriesOfType('expense')
        .firstWhere((m) => m['name'] == 'জেনারেটর তেল');
    expect(
      await PartnerFinanceService.updateCategory(
        rec['id'].toString(),
        isActive: false,
      ),
      isTrue,
    );
    expect(
      PartnerFinanceService.expenseCategoryNames,
      isNot(contains('জেনারেটর তেল')),
    );
    expect(
      await PartnerFinanceService.deleteCategory(rec['id'].toString()),
      isTrue,
    );
  });

  test('add account via API appears in list', () async {
    final ok = await PartnerFinanceService.addAccount(
      name: 'নগদ মার্চেন্ট',
      type: 'mfs',
      provider: 'নগদ (Nagad)',
      accountNumber: '01812345678',
      openingBalance: 500,
    );
    expect(ok, isTrue);
    expect(
      PartnerFinanceService.accounts.any((a) => a.name == 'নগদ মার্চেন্ট'),
      isTrue,
    );
  });

  test('invoice settings save + load via API', () async {
    InvoiceSettings.footerNote = 'ধন্যবাদ!';
    InvoiceSettings.showSignature = true;
    expect(await InvoiceSettings.save(), isTrue);
    expect(mock.invoiceSettings['footer_note'], 'ধন্যবাদ!');
    InvoiceSettings.footerNote = 'changed';
    await InvoiceSettings.load(force: true);
    expect(InvoiceSettings.footerNote, 'ধন্যবাদ!');
    expect(InvoiceSettings.showSignature, isTrue);
  });

  test('product extra fields round-trip', () async {
    final ok = await PartnerFinanceService.addQuickProduct(
      name: 'প্যারাসিটামল',
      unit: 'পাতা (Strip)',
      buyPrice: 10,
      sellPrice: 15,
      stock: 100,
      category: 'নিত্যপণ্য',
      sku: 'MED-1',
      extra: {
        'expiry_date': '2027-06-01',
        'batch_no': 'BX9',
        'brand': 'Beximco',
      },
    );
    expect(ok, isTrue);
    final p = PartnerFinanceService.products.firstWhere(
      (p) => p.name == 'প্যারাসিটামল',
    );
    expect(p.expiryDate, '2027-06-01');
    expect(p.batchNo, 'BX9');
    expect(p.brand, 'Beximco');
    expect(p.buyPrice, 10);
    expect(p.sellPrice, 15);
  });

  test('barcode painter produces real Code128 elements', () {
    expect(RealBarcodePainter.isEncodable('PD-1'), isTrue);
    expect(RealBarcodePainter.isEncodable('8941234567890'), isTrue);
    expect(RealBarcodePainter.isEncodable(''), isFalse);
    final elements = RealBarcodePainter.elementsFor('PD-1')!;
    expect(elements.length, greaterThan(10));
  });

  test('transfer moves balance via cashbook, excluded from flow', () async {
    final ok = await PartnerFinanceService.transferFunds(
      fromAccId: '2',
      toAccId: '1',
      amount: 100,
    );
    expect(ok, isTrue);
    final transfers = PartnerFinanceService.transactions.where(
      (t) => t.category.contains('ট্রান্সফার'),
    );
    expect(transfers.length, 2);
    expect(
      transfers.every((t) => !PartnerFinanceService.countsAsFlow(t)),
      isTrue,
    );
  });
}
