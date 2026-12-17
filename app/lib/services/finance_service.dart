import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'api_service.dart';
import 'auth_service.dart';
import 'calc.dart';

class CatalogProductTemplate {
  final String name;
  final String category;
  final String unit;
  final double buyPrice;
  final double sellPrice;
  final String imageAsset;
  final List<String> keywords;

  const CatalogProductTemplate({
    required this.name,
    required this.category,
    required this.unit,
    required this.buyPrice,
    required this.sellPrice,
    required this.imageAsset,
    this.keywords = const [],
  });
}

/// API-backed data layer. In-memory cache only — populated exclusively
/// from the live API (dashboard/products/categories/orders/cashbook/
/// purchases/staff). No seed/demo data, no business data in
/// SharedPreferences. Modules without an endpoint call [_pending]:
/// they show "API pending" and never fake-save.
class PartnerFinanceService {
  static String get activeOutletName {
    final shop = AuthService.cachedAccount?.shopName ?? '';
    return shop.isNotEmpty ? shop : 'আমার দোকান';
  }

  static List<ShopOutlet> outlets = [];
  static List<LedgerTransaction> transactions = [];
  static List<BusinessProduct> products = [];
  static List<BusinessParty> parties = [];
  static List<PaymentAccount> accounts = [];
  static List<BusinessSaleInvoice> invoices = [];
  static List<BusinessNote> notes = [];
  static List<OnlineOrder> orders = [];
  static List<QuotationRecord> quotations = [];
  static List<String> categories = [];
  static List<StaffMember> staffMembers = [];
  static List<Map<String, dynamic>> purchases = [];
  static Map<String, dynamic> dashboard = {};
  static final Map<String, String> _categoryIds = {};

  static bool loading = false;
  static String? lastError;
  static bool loadedOnce = false;

  /// Bumped after every refresh/mutation so screens can rebuild.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static void _bump() => revision.value++;

  static Future<void> init() async {
    // Nothing local to load. Data arrives via refresh() after login.
    await ApiService.token(); // also clears legacy mock keys
  }

  static void clear() {
    transactions = [];
    products = [];
    parties = [];
    accounts = [];
    invoices = [];
    orders = [];
    categories = [];
    staffMembers = [];
    purchases = [];
    dashboard = {};
    loadedOnce = false;
    lastError = null;
    _bump();
  }

  /// Load all API modules. Partial failures keep other modules and set
  /// [lastError] (shown by home screen); never falls back to fake data.
  static Future<void> refresh() async {
    if (loading) return;
    loading = true;
    _bump();
    final errors = <String>[];
    Future<dynamic> safe(String route) async {
      try {
        return await ApiService.get(route);
      } on ApiException catch (e) {
        errors.add(e.message);
        return null;
      }
    }

    final results = await Future.wait([
      safe('dashboard'),
      safe('products'),
      safe('categories'),
      safe('orders'),
      safe('cashbook'),
      safe('purchases'),
      safe('staff'),
    ]);
    if (results[0] != null) {
      dashboard = ApiService.mapOf(results[0], ['dashboard', 'summary']);
    }
    if (results[2] != null) _parseCategories(results[2]);
    if (results[1] != null) {
      products = ApiService.listOf(results[1], [
        'products',
      ]).map(_productFromApi).toList();
    }
    if (results[3] != null) _parseOrders(results[3]);
    if (results[4] != null) _parseCashbook(results[4]);
    if (results[5] != null) {
      purchases = ApiService.listOf(results[5], ['purchases']);
    }
    if (results[6] != null) {
      staffMembers = ApiService.listOf(results[6], ['staff', 'staffs'])
          .map(
            (m) => StaffMember(
              id: apiStr(m, ['id']),
              name: apiStr(m, ['name']),
              role: apiStr(m, ['role'], 'Salesman'),
              permissionsSummary: apiStr(m, [
                'permissions',
                'permissions_summary',
                'note',
              ]),
            ),
          )
          .toList();
    }
    _deriveParties();
    _deriveAccounts();
    outlets = [
      ShopOutlet(
        id: 'main',
        name: activeOutletName,
        location: AuthService.cachedAccount?.address ?? '',
        salesTotal: monthlySales,
      ),
    ];
    lastError = errors.isEmpty ? null : errors.first;
    if (lastError != null && !loadedOnce) {
      ApiService.showNotice(lastError!);
    }
    loadedOnce = true;
    loading = false;
    _bump();
  }

  static void _parseCategories(dynamic res) {
    categories = [];
    _categoryIds.clear();
    for (final m in ApiService.listOf(res, ['categories'])) {
      final name = apiStr(m, ['name', 'title']);
      if (name.isEmpty) continue;
      categories.add(name);
      final id = apiStr(m, ['id']);
      if (id.isNotEmpty) _categoryIds[name] = id;
    }
    // Plain string list shape: ["cat", ...]
    if (categories.isEmpty && res is Map && res['data'] is List) {
      for (final e in res['data'] as List) {
        if (e is String && e.isNotEmpty) categories.add(e);
      }
    }
  }

  static BusinessProduct _productFromApi(Map<String, dynamic> m) {
    var category = apiStr(m, ['category_name', 'category']);
    if (category.isEmpty) {
      final cid = apiStr(m, ['category_id']);
      category = _categoryIds.entries
          .firstWhere(
            (e) => e.value == cid,
            orElse: () => const MapEntry('', ''),
          )
          .key;
    }
    final name = apiStr(m, ['name', 'title']);
    return BusinessProduct(
      id: apiStr(m, ['id', 'product_id']),
      name: name,
      sku: apiStr(m, ['sku', 'barcode'], ''),
      category: category.isEmpty ? 'নিত্যপণ্য' : category,
      unit: apiStr(m, ['unit'], 'পিস'),
      stock: apiNum(m, ['stock', 'qty', 'quantity', 'stock_qty']),
      branch2Stock: 0,
      buyPrice: apiNum(m, [
        'buy_price',
        'purchase_price',
        'cost_price',
        'buyPrice',
      ]),
      sellPrice: apiNum(m, ['sell_price', 'price', 'sale_price', 'sellPrice']),
      warranty: apiStr(m, ['warranty'], 'প্রযোজ্য নয়'),
      isActive: m['is_active'] != 0 && m['is_active'] != false,
      minAlertStock: apiNum(m, ['min_stock', 'alert_stock'], 5).round(),
      imageAsset: defaultImageForProduct(name, category),
    );
  }

  static void _parseOrders(dynamic res) {
    final raw = ApiService.listOf(res, ['orders']);
    invoices = [];
    orders = [];
    for (final m in raw) {
      final itemsRaw = m['items'] is List ? m['items'] as List : const [];
      final items = itemsRaw.whereType<Map>().map((e) {
        final im = e.map((k, v) => MapEntry(k.toString(), v));
        return <String, dynamic>{
          'id': apiStr(im, ['product_id', 'id']),
          'name': apiStr(im, ['name', 'product_name']),
          'price': apiNum(im, ['price', 'sell_price', 'unit_price']),
          'qty': apiNum(im, ['qty', 'quantity'], 1),
          'unit': apiStr(im, ['unit'], 'পিস'),
        };
      }).toList();
      final total = apiNum(m, ['total', 'total_amount', 'grand_total']);
      final paid = apiNum(m, ['paid', 'paid_amount']);
      final due = m.containsKey('due') || m.containsKey('due_amount')
          ? apiNum(m, ['due', 'due_amount'])
          : Calc.due(total: total, paid: paid);
      final inv = BusinessSaleInvoice(
        invoiceNo: apiStr(m, ['invoice_no', 'order_no', 'id']),
        customerName: apiStr(m, ['customer_name', 'customer'], 'সাধারণ ক্রেতা'),
        customerPhone: apiStr(m, [
          'customer_mobile',
          'customer_phone',
          'mobile',
        ]),
        items: items,
        subtotal: apiNum(m, ['subtotal'], total),
        discount: apiNum(m, ['discount']),
        deliveryCharge: apiNum(m, ['delivery_charge', 'delivery']),
        vatAmount: apiNum(m, ['vat', 'vat_amount']),
        total: total,
        paidAmount: Calc.keptPaid(total: total, paid: paid),
        dueAmount: due,
        paymentMethod: apiStr(m, ['payment_method', 'method'], 'ক্যাশ'),
        date: apiDate(m, ['created_at', 'date', 'order_date']),
      );
      invoices.add(inv);
      orders.add(
        OnlineOrder(
          orderId: inv.invoiceNo,
          customerName: inv.customerName,
          address: apiStr(m, ['address', 'customer_address']),
          distance: '',
          items: items
              .map((i) => '${i['name']} ×${(i['qty'] as num).round()}')
              .toList(),
          totalAmount: total,
          commissionRate: 0,
          isPrepaid: due <= 0,
          status: _orderStatus(apiStr(m, ['status'])),
        ),
      );
    }
  }

  static OrderStatus _orderStatus(String s) {
    switch (s.toLowerCase()) {
      case 'packing':
      case 'processing':
        return OrderStatus.packing;
      case 'ready':
      case 'ready_for_pickup':
      case 'shipped':
        return OrderStatus.readyForPickup;
      case 'completed':
      case 'delivered':
      case 'done':
        return OrderStatus.completed;
      default:
        return OrderStatus.pending;
    }
  }

  static String _accountTypeOf(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('bank') || s.contains('ব্যাংক')) return 'bank';
    if (s.contains('bkash') ||
        s.contains('nagad') ||
        s.contains('rocket') ||
        s.contains('mfs') ||
        s.contains('mobile') ||
        s.contains('মোবাইল')) {
      return 'mfs';
    }
    return 'cash';
  }

  static void _parseCashbook(dynamic res) {
    transactions =
        ApiService.listOf(res, ['cashbook', 'entries', 'transactions']).map((
          m,
        ) {
          final typeRaw = apiStr(m, [
            'type',
            'entry_type',
            'direction',
          ]).toLowerCase();
          final isIn =
              typeRaw.contains('in') ||
              typeRaw.contains('income') ||
              typeRaw.contains('credit') ||
              typeRaw.contains('আয়') ||
              typeRaw.contains('জমা');
          final title = apiStr(m, [
            'title',
            'name',
            'customer_name',
            'category',
          ], isIn ? 'আয়' : 'খরচ');
          final note = apiStr(m, ['note', 'description', 'details']);
          final cat = apiStr(m, ['category']);
          return LedgerTransaction(
            id: apiStr(m, [
              'id',
            ], 'CB-${apiDate(m, ['created_at']).millisecondsSinceEpoch}'),
            customerName: title,
            amount: apiNum(m, ['amount']).abs(),
            type: cat.contains('উত্তোলন') || typeRaw.contains('drawing')
                ? TransactionType.drawings
                : (isIn ? TransactionType.cashIn : TransactionType.dueOut),
            note: note.isNotEmpty ? note : cat,
            accountType: _accountTypeOf(
              apiStr(m, [
                'account_type',
                'payment_method',
                'method',
                'account',
              ]),
            ),
            branchName: activeOutletName,
            timestamp: apiDate(m, ['created_at', 'date', 'entry_date']),
          );
        }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  /// Dena-pawna parties derived from real order/purchase dues
  /// (no parties endpoint in contract — read-only list).
  static void _deriveParties() {
    final byKey = <String, BusinessParty>{};
    for (final inv in invoices) {
      if (inv.dueAmount <= 0) continue;
      final key = 'c:${inv.customerPhone}|${inv.customerName}';
      final existing = byKey[key];
      if (existing != null) {
        existing.dueBalance += inv.dueAmount;
      } else {
        byKey[key] = BusinessParty(
          id: key,
          type: 'customer',
          name: inv.customerName,
          phone: inv.customerPhone,
          dueBalance: inv.dueAmount,
        );
      }
    }
    for (final p in purchases) {
      final total = apiNum(p, ['total', 'total_amount', 'amount']);
      final paid = apiNum(p, ['paid', 'paid_amount']);
      final due = p.containsKey('due') || p.containsKey('due_amount')
          ? apiNum(p, ['due', 'due_amount'])
          : Calc.purchaseDue(total: total, paid: paid);
      if (due <= 0) continue;
      final name = apiStr(p, ['supplier_name', 'supplier'], 'সাপ্লায়ার');
      final phone = apiStr(p, ['supplier_mobile', 'supplier_phone', 'mobile']);
      final key = 's:$phone|$name';
      final existing = byKey[key];
      if (existing != null) {
        existing.dueBalance -= due;
      } else {
        byKey[key] = BusinessParty(
          id: key,
          type: 'supplier',
          name: name,
          phone: phone,
          dueBalance: -due,
        );
      }
    }
    parties = byKey.values.toList();
  }

  /// Account balances derived from cashbook (in-out per method),
  /// overridden by dashboard figures when the API provides them.
  static void _deriveAccounts() {
    double bal(String type) => Calc.cashBalance(
      ins: transactions
          .where(
            (t) => t.accountType == type && t.type == TransactionType.cashIn,
          )
          .map((t) => t.amount),
      outs: transactions
          .where(
            (t) => t.accountType == type && t.type != TransactionType.cashIn,
          )
          .map((t) => t.amount),
    );
    double dash(List<String> keys, double fb) =>
        dashboard.isEmpty ? fb : apiNum(dashboard, keys, fb);
    accounts = [
      PaymentAccount(
        id: 'cash',
        name: 'ক্যাশ (হাতে নগদ)',
        type: 'cash',
        balance: dash(['cash_balance', 'cash'], bal('cash')),
      ),
      PaymentAccount(
        id: 'bank',
        name: 'ব্যাংক',
        type: 'bank',
        balance: dash(['bank_balance', 'bank'], bal('bank')),
      ),
      PaymentAccount(
        id: 'mfs',
        name: 'মোবাইল ব্যাংকিং',
        type: 'mfs',
        balance: dash(['mfs_balance', 'mfs', 'mobile_banking'], bal('mfs')),
      ),
    ];
  }

  // ================= GETTERS (real data only) =================
  static double get totalBalance => accounts.fold(0.0, (s, a) => s + a.balance);
  static double get cashBalance => balanceByType('cash');
  static double get bankBalance => balanceByType('bank');
  static double get mfsBalance => balanceByType('mfs');
  static double get bankAndMfsBalance => bankBalance + mfsBalance;

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  static bool _isThisMonth(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month;
  }

  static double get cashInToday => transactions
      .where(
        (t) =>
            t.type == TransactionType.cashIn &&
            _isSameDay(t.timestamp, DateTime.now()),
      )
      .fold(0.0, (s, t) => s + t.amount);

  static double get cashOutToday => transactions
      .where(
        (t) =>
            t.type != TransactionType.cashIn &&
            _isSameDay(t.timestamp, DateTime.now()),
      )
      .fold(0.0, (s, t) => s + t.amount);

  /// Today's billed sales (order totals), not cash collected.
  static double get salesToday => invoices
      .where((i) => _isSameDay(i.date, DateTime.now()))
      .fold(0.0, (s, i) => s + i.total);

  static double _dashOr(List<String> keys, double computed) =>
      dashboard.isEmpty ? computed : apiNum(dashboard, keys, computed);

  /// This month's cash receipts (cashbook in). Dashboard wins if given.
  static double get monthlyIncome => _dashOr(
    ['monthly_income', 'month_income', 'income'],
    transactions
        .where(
          (t) => t.type == TransactionType.cashIn && _isThisMonth(t.timestamp),
        )
        .fold(0.0, (s, t) => s + t.amount),
  );

  /// This month's billed sales (order totals).
  static double get monthlySales => _dashOr(
    ['monthly_sales', 'month_sales', 'sales', 'total_sales'],
    invoices
        .where((i) => _isThisMonth(i.date))
        .fold(0.0, (s, i) => s + i.total),
  );

  /// This month's cash out (expenses + purchase payments in cashbook).
  static double get monthlyExpenses => _dashOr(
    ['monthly_expenses', 'month_expenses', 'expenses', 'total_expenses'],
    transactions
        .where(
          (t) => t.type != TransactionType.cashIn && _isThisMonth(t.timestamp),
        )
        .fold(0.0, (s, t) => s + t.amount),
  );

  /// Net profit = sales revenue - COGS - expenses (dashboard wins).
  /// COGS from order items matched to product buy prices; unmatched
  /// items contribute 0 cost (labelled partial in audit report).
  static double get netProfit {
    if (dashboard.isNotEmpty &&
        (dashboard.containsKey('net_profit') ||
            dashboard.containsKey('profit'))) {
      return apiNum(dashboard, ['net_profit', 'profit']);
    }
    var cogs = 0.0;
    for (final inv in invoices.where((i) => _isThisMonth(i.date))) {
      for (final item in inv.items) {
        final idx = products.indexWhere((p) => p.id == item['id']?.toString());
        if (idx != -1) {
          cogs +=
              products[idx].buyPrice * ((item['qty'] as num?)?.toDouble() ?? 0);
        }
      }
    }
    final revenue = invoices
        .where((i) => _isThisMonth(i.date))
        .fold(0.0, (s, i) => s + (i.subtotal - i.discount));
    return Calc.netProfit(
      revenue: revenue,
      costOfGoods: cogs,
      expenses: monthlyExpenses,
    );
  }

  static double get totalCustomerDues => _dashOr(
    ['customer_due', 'total_customer_due', 'receivable'],
    parties
        .where((p) => p.type == 'customer' && p.dueBalance > 0)
        .fold(0.0, (s, p) => s + p.dueBalance),
  );

  static double get totalSupplierPayables => _dashOr(
    ['supplier_due', 'total_supplier_due', 'payable'],
    parties
        .where((p) => p.type == 'supplier' && p.dueBalance < 0)
        .fold(0.0, (s, p) => s + p.dueBalance.abs()),
  );

  static double get totalStockUnits =>
      products.fold(0.0, (s, p) => s + (p.stock > 0 ? p.stock : 0));
  static double get totalStockValue =>
      Calc.stockValue(products.map((p) => (stock: p.stock, price: p.buyPrice)));
  static double get totalStockSellValue => Calc.stockValue(
    products.map((p) => (stock: p.stock, price: p.sellPrice)),
  );
  static int get lowStockCount => products.where((p) => p.isLowStock).length;
  static int get pendingOrderCount =>
      orders.where((o) => o.status == OrderStatus.pending).length;

  // Settlement: no fake gross/commission. Real completed-order total only.
  static double get priyodealSettlementGross => orders
      .where((o) => o.status == OrderStatus.completed)
      .fold(0.0, (s, o) => s + o.totalAmount);
  static double get priyodealSettlementCommission =>
      apiNum(dashboard, ['settlement_commission', 'commission']);
  static double get priyodealSettlementNet =>
      priyodealSettlementGross - priyodealSettlementCommission;

  // Bengali numeral formatter (Indian/BD grouping). Keeps minus sign;
  // rounds to whole taka for display only.
  static String toBn(num val) {
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    final negative = val < 0;
    final digits = val.abs().round().toString();
    final buf = StringBuffer();
    int count = 0;
    for (int i = digits.length - 1; i >= 0; i--) {
      buf.write(bn[en.indexOf(digits[i])]);
      count++;
      if (i > 0 && (count == 3 || (count > 3 && (count - 3) % 2 == 0))) {
        buf.write(',');
      }
    }
    return '${negative ? '-' : ''}${buf.toString().split('').reversed.join()}';
  }

  static String formatTaka(num val) => '৳ ${toBn(val)}';

  static double balanceByType(String accountType) => accounts
      .where((a) => a.type == accountType)
      .fold(0.0, (s, a) => s + a.balance);

  static String accountTypeLabel(String accountType) {
    switch (accountType) {
      case 'bank':
        return 'ব্যাংক';
      case 'mfs':
        return 'মোবাইল ব্যাংকিং';
      default:
        return 'ক্যাশ (হাতে নগদ)';
    }
  }

  static String formatBnDate(DateTime dt) {
    const months = [
      'জানু',
      'ফেব্রু',
      'মার্চ',
      'এপ্রিল',
      'মে',
      'জুন',
      'জুলাই',
      'আগস্ট',
      'সেপ্টে',
      'অক্টো',
      'নভে',
      'ডিসে',
    ];
    return '${toBn(dt.day)} ${months[dt.month - 1]} ${toBn(dt.year)}';
  }

  static String formatBnDateTime(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minStr = toBn(dt.minute).padLeft(2, '০');
    return '${formatBnDate(dt)} • ${toBn(hour12)}:$minStr $period';
  }

  // ================= PENDING (no endpoint) =================
  /// Show API-pending notice; returns false so callers can stop.
  /// Never mutates local data, never claims saved.
  static bool _pending() {
    ApiService.showNotice(ApiPendingException().message);
    return false;
  }

  /// Run an API mutation; on failure show the server message and
  /// return false (callers must not show success / pop as saved).
  static Future<bool> _run(Future<void> Function() fn) async {
    try {
      await fn();
      return true;
    } on ApiException catch (e) {
      ApiService.showNotice(e.message);
      return false;
    }
  }

  /// Legacy no-op kept for call-site compatibility: persistence is the
  /// API now, there is nothing to save locally.
  static Future<void> save() async {}

  // ================= ACTIONS (API) =================

  /// POS sale -> POST orders. Server computes total/due/change;
  /// local Calc mirrors it for the receipt. Throws on API failure so
  /// the checkout screen can show the error (no fake invoice).
  static Future<BusinessSaleInvoice> addSale({
    required String customerName,
    required String customerPhone,
    required List<Map<String, dynamic>> items,
    required double subtotal,
    double discount = 0,
    double deliveryCharge = 0,
    double vatAmount = 0,
    required double total,
    required double paidAmount,
    required double dueAmount,
    required String paymentMethod,
    String accountType = 'cash',
    String? accountId,
  }) async {
    final apiItems = items
        .map(
          (i) => {
            'product_id':
                int.tryParse(i['id']?.toString() ?? '') ?? i['id']?.toString(),
            'qty': (i['qty'] as num?)?.toDouble() ?? 1,
            'price': (i['price'] as num?)?.toDouble(),
          },
        )
        .toList();
    final res = await ApiService.post('orders', {
      'items': apiItems,
      'paid': paidAmount,
      'discount': discount,
      'delivery_charge': deliveryCharge,
      'vat': vatAmount,
      'customer_name': customerName,
      'customer_mobile': customerPhone,
      'payment_method': accountType,
    });
    final order = ApiService.mapOf(res, ['order']);
    final serverTotal = apiNum(order, ['total', 'total_amount'], total);
    final serverDue =
        order.containsKey('due') || order.containsKey('due_amount')
        ? apiNum(order, ['due', 'due_amount'])
        : Calc.due(total: serverTotal, paid: paidAmount);
    final invoice = BusinessSaleInvoice(
      invoiceNo: apiStr(order, [
        'invoice_no',
        'order_no',
        'id',
      ], 'INV-${DateTime.now().millisecondsSinceEpoch}'),
      customerName: customerName,
      customerPhone: customerPhone,
      items: items,
      subtotal: subtotal,
      discount: discount,
      deliveryCharge: deliveryCharge,
      vatAmount: vatAmount,
      total: serverTotal,
      paidAmount: Calc.keptPaid(total: serverTotal, paid: paidAmount),
      dueAmount: serverDue,
      paymentMethod: paymentMethod,
      date: DateTime.now(),
    );
    await refresh();
    return invoice;
  }

  /// Purchase -> POST purchases (stock + supplier due handled server-side).
  static Future<bool> addPurchase({
    required String supplierId,
    String? productId,
    double qty = 0,
    List<Map<String, dynamic>>? cartItems,
    required double totalAmount,
    required double paidAmount,
    required String accountType,
    String? accountId,
    String note = 'পণ্য ক্রয় / স্টক ইন',
    String supplierName = '',
    String supplierMobile = '',
  }) async {
    return _run(() async {
      final items = (cartItems ?? [])
          .where((i) => ((i['qty'] as num?)?.toDouble() ?? 0) > 0)
          .map(
            (i) => {
              'product_id':
                  int.tryParse(i['id']?.toString() ?? '') ??
                  i['id']?.toString(),
              'name': (i['name'] ?? '').toString(),
              'qty': (i['qty'] as num?)?.toDouble() ?? 0,
              'buy_price': (i['buyPrice'] as num?)?.toDouble() ?? 0,
              'sell_price': (i['sellPrice'] as num?)?.toDouble() ?? 0,
              'unit': (i['unit'] ?? 'পিস').toString(),
              'category': (i['category'] ?? '').toString(),
            },
          )
          .toList();
      if (items.isEmpty && productId != null && qty > 0) {
        items.add({'product_id': productId, 'qty': qty});
      }
      await ApiService.post('purchases', {
        'supplier_id': int.tryParse(supplierId) ?? supplierId,
        'supplier_name': supplierName,
        'supplier_mobile': supplierMobile,
        'items': items,
        'total': totalAmount,
        'paid': paidAmount,
        'payment_method': accountType,
        'note': note,
      });
      await refresh();
    });
  }

  /// Expense / income entry -> POST cashbook.
  static Future<bool> addExpense({
    required String title,
    required double amount,
    required String accountType,
    String? accountId,
    required String note,
    bool isOwnerDrawing = false,
  }) async {
    return _run(() async {
      await ApiService.post('cashbook', {
        'type': 'out',
        'title': title,
        'category': isOwnerDrawing ? 'মালিকের উত্তোলন' : title,
        'amount': amount,
        'payment_method': accountType,
        'note': note,
      });
      await refresh();
    });
  }

  static Future<bool> addAccountEntry({
    required String accountType,
    required String title,
    required double amount,
    required bool isDeposit,
    String note = '',
  }) async {
    return _run(() async {
      await ApiService.post('cashbook', {
        'type': isDeposit ? 'in' : 'out',
        'title': title,
        'category': title,
        'amount': amount,
        'payment_method': accountType,
        'note': note,
      });
      await refresh();
    });
  }

  // Cashbook edit/delete: no endpoint in contract.
  static Future<bool> updateExpenseTransaction({
    required String txId,
    required String title,
    required double newAmount,
    required String newAccountType,
    required String note,
  }) async => _pending();

  static Future<bool> deleteExpenseTransaction(String txId) async => _pending();

  /// Cash closing adjustment -> cashbook entry for the difference.
  /// Drawings recorded as out entry. Returns diff (surplus+/shortage-).
  static Future<double?> reconcileCashBox({
    required double countedCash,
    required double ownerDrawings,
    String note = '',
  }) async {
    try {
      final expected = cashBalance;
      final diff = Calc.cashClosingDiff(
        expected: expected,
        counted: countedCash,
        drawings: ownerDrawings,
      );
      if (ownerDrawings > 0) {
        await ApiService.post('cashbook', {
          'type': 'out',
          'title': 'মালিক নিল (ক্যাশ ক্লোজিং)',
          'category': 'মালিকের উত্তোলন',
          'amount': ownerDrawings,
          'payment_method': 'cash',
          'note': note,
        });
      }
      if (diff != 0) {
        await ApiService.post('cashbook', {
          'type': diff > 0 ? 'in' : 'out',
          'title': diff > 0 ? 'ক্যাশ বেচা (সমন্বিত)' : 'ক্যাশবক্স ঘাটতি সমন্বয়',
          'category': 'ক্যাশ ক্লোজিং',
          'amount': diff.abs(),
          'payment_method': 'cash',
          'note': note.isEmpty
              ? 'দৈনিক ক্যাশ মিলাই'
              : 'দৈনিক ক্যাশ মিলাই • $note',
        });
      }
      await refresh();
      return diff;
    } on ApiException catch (e) {
      ApiService.showNotice(e.message);
      return null;
    }
  }

  // Branch stock transfer: no outlet endpoint.
  static Future<bool> transferStockBetweenBranches({
    required String productId,
    required double qty,
    required bool fromMainToBranch2,
    double transferCost = 0,
  }) async => _pending();

  static List<String> unitsForCategory(String category) {
    final c = category.trim();
    if (c.contains('তেল') ||
        c.contains('পানীয়') ||
        c.contains('তরল') ||
        c.contains('ঘি')) {
      return ['লিটার', 'মিলি', 'বোতল', 'জার', 'পিস'];
    }
    if (c.contains('চাল') ||
        c.contains('ডাল') ||
        c.contains('মসলা') ||
        c.contains('আটা') ||
        c.contains('শস্য')) {
      return ['কেজি', 'গ্রাম', 'বস্তা', 'মণ', 'প্যাকেট'];
    }
    if (c.contains('ইলেকট্রনিক্স') ||
        c.contains('যন্ত্র') ||
        c.contains('মোবাইল')) {
      return ['পিস', 'সেট', 'বক্স'];
    }
    if (c.contains('কাপড়') || c.contains('পোশাক') || c.contains('গজ')) {
      return ['পিস', 'গজ', 'ডজন', 'সেট'];
    }
    return [
      'পিস',
      'কেজি',
      'গ্রাম',
      'লিটার',
      'মিলি',
      'বোতল',
      'প্যাকেট',
      'বস্তা',
      'ডজন',
      'হালি',
    ];
  }

  static String defaultUnitForCategory(String category) =>
      unitsForCategory(category).first;

  static String defaultImageForProduct(String name, String category) {
    final hay = '$name $category'.toLowerCase();
    if (hay.contains('তেল') || hay.contains('oil') || hay.contains('ঘি')) {
      return 'assets/images/products/prod_oil.png';
    }
    if (hay.contains('চাল') ||
        hay.contains('rice') ||
        hay.contains('ডাল') ||
        hay.contains('আটা')) {
      return 'assets/images/products/prod_rice.jpg';
    }
    if (hay.contains('ডিম') || hay.contains('egg')) {
      return 'assets/images/products/prod_eggs.jpg';
    }
    if (hay.contains('দুধ') || hay.contains('milk') || hay.contains('চা')) {
      return 'assets/images/products/prod_milk.png';
    }
    if (hay.contains('কুকার') ||
        hay.contains('ব্লেন্ডার') ||
        hay.contains('ইলেকট্রনিক্স')) {
      return 'assets/images/products/prod_cooker.png';
    }
    return 'assets/images/products/prod_sugar.png';
  }

  // Suggestion templates only (name/price hints for quick add) — not
  // business data; nothing here is shown as the shop's own stock/sales.
  static const List<CatalogProductTemplate> masterCatalog = [
    CatalogProductTemplate(
      name: 'রূপচাঁদা সয়াবিন তেল (১ লিটার)',
      category: 'তেল ও ঘি',
      unit: 'লিটার',
      buyPrice: 172,
      sellPrice: 185,
      imageAsset: 'assets/images/products/prod_oil.png',
      keywords: ['ত', 'তে', 'তেল', 'oil', 'soybean', 'rupchanda'],
    ),
    CatalogProductTemplate(
      name: 'রূপচাঁদা সয়াবিন তেল (৫ লিটার)',
      category: 'তেল ও ঘি',
      unit: 'লিটার',
      buyPrice: 830,
      sellPrice: 875,
      imageAsset: 'assets/images/products/prod_oil.png',
      keywords: ['ত', 'তে', 'তেল', 'oil', '5l'],
    ),
    CatalogProductTemplate(
      name: 'তীর ফোর্টিফাইড সয়াবিন তেল (১ লি.)',
      category: 'তেল ও ঘি',
      unit: 'লিটার',
      buyPrice: 168,
      sellPrice: 180,
      imageAsset: 'assets/images/products/prod_oil.png',
      keywords: ['ত', 'তে', 'তেল', 'teer', 'oil'],
    ),
    CatalogProductTemplate(
      name: 'পুষ্টি সয়াবিন তেল (২ লিটার)',
      category: 'তেল ও ঘি',
      unit: 'বোতল',
      buyPrice: 335,
      sellPrice: 360,
      imageAsset: 'assets/images/products/prod_oil.png',
      keywords: ['ত', 'তে', 'তেল', 'pusti', 'oil'],
    ),
    CatalogProductTemplate(
      name: 'রাঁধুনী খাঁটি সরিষার তেল (৫০০ মিলি)',
      category: 'তেল ও ঘি',
      unit: 'বোতল',
      buyPrice: 160,
      sellPrice: 185,
      imageAsset: 'assets/images/products/prod_oil.png',
      keywords: ['ত', 'তে', 'তেল', 'স', 'সরিষা', 'mustard', 'oil'],
    ),
    CatalogProductTemplate(
      name: 'মিনিকেট প্রিমিয়াম চাল (২৫ কেজি)',
      category: 'চাল ও ডাল',
      unit: 'বস্তা',
      buyPrice: 1650,
      sellPrice: 1800,
      imageAsset: 'assets/images/products/prod_rice.jpg',
      keywords: ['চ', 'চা', 'চাল', 'ম', 'মিনিকেট', 'rice'],
    ),
    CatalogProductTemplate(
      name: 'নাজিরশাইল চাল (৫ কেজি)',
      category: 'চাল ও ডাল',
      unit: 'কেজি',
      buyPrice: 410,
      sellPrice: 450,
      imageAsset: 'assets/images/products/prod_rice.jpg',
      keywords: ['চ', 'চা', 'চাল', 'নাজির', 'rice'],
    ),
    CatalogProductTemplate(
      name: 'প্রাণ চিনিগুড়া পোলাও চাল (১ কেজি)',
      category: 'চাল ও ডাল',
      unit: 'কেজি',
      buyPrice: 142,
      sellPrice: 160,
      imageAsset: 'assets/images/products/prod_rice.jpg',
      keywords: ['চ', 'চা', 'চাল', 'পোলাও', 'rice'],
    ),
    CatalogProductTemplate(
      name: 'দেশি মসুর ডাল (১ কেজি)',
      category: 'চাল ও ডাল',
      unit: 'কেজি',
      buyPrice: 128,
      sellPrice: 145,
      imageAsset: 'assets/images/products/prod_rice.jpg',
      keywords: ['ড', 'ডাল', 'dal'],
    ),
    CatalogProductTemplate(
      name: 'তীর পরিশোধিত চিনি (১ কেজি)',
      category: 'নিত্যপণ্য',
      unit: 'কেজি',
      buyPrice: 130,
      sellPrice: 140,
      imageAsset: 'assets/images/products/prod_sugar.png',
      keywords: ['চ', 'চি', 'চিনি', 'ত', 'তীর', 'sugar'],
    ),
    CatalogProductTemplate(
      name: 'ফ্রেশ আটা (২ কেজি প্যাকেট)',
      category: 'নিত্যপণ্য',
      unit: 'প্যাকেট',
      buyPrice: 112,
      sellPrice: 125,
      imageAsset: 'assets/images/products/prod_sugar.png',
      keywords: ['আ', 'আটা', 'atta', 'flour'],
    ),
    CatalogProductTemplate(
      name: 'এসিআই পিওর লবণ (১ কেজি)',
      category: 'নিত্যপণ্য',
      unit: 'কেজি',
      buyPrice: 36,
      sellPrice: 42,
      imageAsset: 'assets/images/products/prod_sugar.png',
      keywords: ['ল', 'লবণ', 'salt'],
    ),
    CatalogProductTemplate(
      name: 'ফ্রেশ মুরগির ডিম (১ হালি)',
      category: 'নিত্যপণ্য',
      unit: 'হালি',
      buyPrice: 46,
      sellPrice: 52,
      imageAsset: 'assets/images/products/prod_eggs.jpg',
      keywords: ['ড', 'ডি', 'ডিম', 'egg'],
    ),
    CatalogProductTemplate(
      name: 'ডানো ফুল ক্রিম গুঁড়া দুধ (৫০০ গ্রাম)',
      category: 'নিত্যপণ্য',
      unit: 'প্যাকেট',
      buyPrice: 410,
      sellPrice: 445,
      imageAsset: 'assets/images/products/prod_milk.png',
      keywords: ['দ', 'দু', 'দুধ', 'ড', 'milk', 'dano'],
    ),
    CatalogProductTemplate(
      name: 'আড়ং পাস্তুরিত তরল দুধ (১ লিটার)',
      category: 'পানীয় ও স্ন্যাক্স',
      unit: 'লিটার',
      buyPrice: 86,
      sellPrice: 95,
      imageAsset: 'assets/images/products/prod_milk.png',
      keywords: ['দ', 'দু', 'দুধ', 'milk', 'aarong'],
    ),
    CatalogProductTemplate(
      name: 'তাজা ব্ল্যাক চা পাতা (৪০০ গ্রাম)',
      category: 'পানীয় ও স্ন্যাক্স',
      unit: 'প্যাকেট',
      buyPrice: 215,
      sellPrice: 245,
      imageAsset: 'assets/images/products/prod_milk.png',
      keywords: ['ত', 'চ', 'চা', 'tea'],
    ),
    CatalogProductTemplate(
      name: 'ভিশন রাইস কুকার (২.৮ লি.)',
      category: 'ইলেকট্রনিক্স',
      unit: 'পিস',
      buyPrice: 2650,
      sellPrice: 3100,
      imageAsset: 'assets/images/products/prod_cooker.png',
      keywords: ['র', 'রাইস', 'ভ', 'cooker'],
    ),
    CatalogProductTemplate(
      name: 'প্যানাসনিক ৩-ইন-১ ব্লেন্ডার',
      category: 'ইলেকট্রনিক্স',
      unit: 'পিস',
      buyPrice: 5900,
      sellPrice: 6900,
      imageAsset: 'assets/images/products/prod_cooker.png',
      keywords: ['ব', 'ব্লেন্ডার', 'blender'],
    ),
  ];

  static List<CatalogProductTemplate> searchCatalogTemplates(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final results = <CatalogProductTemplate>[];
    final seenNames = <String>{};
    for (final t in masterCatalog) {
      final hitName =
          t.name.toLowerCase().contains(q) ||
          t.category.toLowerCase().contains(q);
      final hitKw = t.keywords.any((k) => k.startsWith(q) || k.contains(q));
      if (hitName || hitKw) {
        if (seenNames.add(t.name)) results.add(t);
      }
    }
    return results.take(6).toList();
  }

  /// Product category -> POST categories.
  static Future<bool> addCategory(String cat) async {
    final trimmed = cat.trim();
    if (trimmed.isEmpty || categories.contains(trimmed)) return true;
    return _run(() async {
      await ApiService.post('categories', {'name': trimmed});
      await refresh();
    });
  }

  /// New product -> POST products.
  static Future<bool> addQuickProduct({
    required String name,
    required String unit,
    double buyPrice = 0,
    double sellPrice = 0,
    double stock = 0,
    String category = 'নিত্যপণ্য',
    String warranty = 'প্রযোজ্য নয়',
    String? sku,
    String? imageAsset,
  }) async {
    return _run(() async {
      await ApiService.post('products', {
        'name': name.trim(),
        'sku': sku?.trim() ?? '',
        'category': category,
        if (_categoryIds[category] != null)
          'category_id':
              int.tryParse(_categoryIds[category]!) ?? _categoryIds[category],
        'unit': unit,
        'stock': stock,
        'buy_price': buyPrice,
        'sell_price': sellPrice,
        'warranty': warranty,
      });
      await refresh();
    });
  }

  /// Product edit -> POST products/update.
  static Future<bool> updateProduct(
    BusinessProduct p, {
    String? name,
    String? category,
    String? unit,
    required double buyPrice,
    required double sellPrice,
    double? stock,
  }) async {
    return _run(() async {
      await ApiService.post('products/update', {
        'id': int.tryParse(p.id) ?? p.id,
        'name': (name ?? p.name).trim(),
        'category': category ?? p.category,
        if (_categoryIds[category ?? p.category] != null)
          'category_id':
              int.tryParse(_categoryIds[category ?? p.category]!) ??
              _categoryIds[category ?? p.category],
        'unit': unit ?? p.unit,
        'buy_price': buyPrice < 0 ? 0 : buyPrice,
        'sell_price': sellPrice < 0 ? 0 : sellPrice,
        if (stock != null) 'stock': stock < 0 ? 0 : stock,
      });
      await refresh();
    });
  }

  static Future<bool> deleteProduct(BusinessProduct p) => _run(() async {
    await ApiService.post('products/delete', {
      'id': int.tryParse(p.id) ?? p.id,
    });
    await refresh();
  });

  static List<LedgerTransaction> transactionsForParty(BusinessParty party) {
    final list = transactions
        .where(
          (t) =>
              t.customerName.contains(party.name) ||
              (party.phone.isNotEmpty && t.note.contains(party.phone)),
        )
        .toList();
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  // Parties (customer/supplier ledger): no endpoint in contract.
  // List is derived read-only from order/purchase dues (see _deriveParties).
  static Future<bool> addParty({
    required String type,
    required String name,
    required String phone,
    String? address,
    String? avatarPath,
    double openingDue = 0,
  }) async => _pending();

  static Future<bool> updateParty({
    required String partyId,
    required String name,
    required String phone,
    String? address,
    String? avatarPath,
    double? dueBalance,
  }) async => _pending();

  static Future<bool> recordPartyNewCredit({
    required String partyId,
    required double amount,
    required bool isSupplierCredit,
    String note = '',
    DateTime? timestamp,
  }) async => _pending();

  /// Due collection/payment recorded in cashbook (real money movement).
  /// NOTE: server-side due reduction needs a parties endpoint — the
  /// derived due list will not drop until that endpoint exists.
  static Future<bool> recordDuePayment({
    required String partyId,
    required double amount,
    bool isSupplierPayment = false,
    String accountType = 'cash',
    String note = '',
    DateTime? timestamp,
  }) async {
    return _run(() async {
      if (amount <= 0) return;
      final idx = parties.indexWhere((p) => p.id == partyId);
      final name = idx != -1 ? parties[idx].name : 'পার্টি';
      // Cap at outstanding due so overpayment cannot flip the balance.
      final outstanding = idx != -1 ? parties[idx].dueBalance.abs() : amount;
      final applied = Calc.applyDuePayment(
        dueAmount: outstanding,
        paid: amount,
      );
      await ApiService.post('cashbook', {
        'type': isSupplierPayment ? 'out' : 'in',
        'title': isSupplierPayment ? '$name (দিলাম/পরিশোধ)' : '$name (পেলাম)',
        'category': isSupplierPayment ? 'সাপ্লায়ার পরিশোধ' : 'বাকি আদায়',
        'amount': applied.newDue == 0 && outstanding > 0
            ? outstanding
            : amount - applied.excess,
        'payment_method': accountType,
        'note': note,
      });
      await refresh();
    });
  }

  /// Staff create/edit -> POST staff (update sends id when present).
  static Future<bool> addStaffMember({
    required String name,
    required String role,
    required String permissionsSummary,
  }) async {
    return _run(() async {
      await ApiService.post('staff', {
        'name': name.trim(),
        'role': role,
        'permissions': permissionsSummary,
      });
      await refresh();
    });
  }

  static Future<bool> updateStaffMember({
    required String staffId,
    required String name,
    required String role,
    required String permissionsSummary,
    String? avatarPath,
  }) async {
    return _run(() async {
      await ApiService.post('staff', {
        'id': int.tryParse(staffId) ?? staffId,
        'name': name.trim(),
        'role': role,
        'permissions': permissionsSummary,
      });
      await refresh();
    });
  }

  // Online order status advance: no status endpoint in contract.
  static Future<bool> advanceOrderStatus(OnlineOrder order) async => _pending();

  // Fund transfer between accounts: no endpoint in contract.
  static Future<bool> transferFunds({
    required String fromAccId,
    required String toAccId,
    required double amount,
    String note = '',
    DateTime? timestamp,
  }) async => _pending();

  // Returns/exchange: no endpoint in contract.
  static Future<bool> recordSaleReturn({
    required String partyId,
    required String partyName,
    required String productId,
    required double qty,
    required double rate,
    required bool isExchange,
    String? exchangeProductId,
    double exchangeQty = 1,
    double exchangeRate = 0,
    required String reason,
    String adjustmentMode = 'due',
    DateTime? timestamp,
  }) async => _pending();

  static Future<bool> recordPurchaseReturn({
    required String supplierId,
    required String supplierName,
    required String productId,
    required double qty,
    required double rate,
    required bool isExchange,
    String? exchangeProductId,
    double exchangeQty = 1,
    double exchangeRate = 0,
    required String reason,
    String adjustmentMode = 'due',
    DateTime? timestamp,
  }) async => _pending();
}
