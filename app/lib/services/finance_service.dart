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
  static String? _selectedOutletOverride;

  static void setActiveOutlet(String name) {
    final trimmed = name.trim();
    _selectedOutletOverride = trimmed.isEmpty ? null : trimmed;
  }

  static String get activeOutletName {
    if (_selectedOutletOverride != null &&
        _selectedOutletOverride!.isNotEmpty) {
      return _selectedOutletOverride!;
    }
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

  /// Raw category records from API (id/name/type/is_active). Product
  /// categories are in [categories]; income/expense ones are exposed
  /// via [incomeCategories]/[expenseCategories].
  static List<Map<String, dynamic>> categoryRecords = [];

  /// GET settings (support whatsapp/email, store url, ...).
  static Map<String, dynamic> settings = {};

  /// GET invoice-settings raw map (InvoiceSettings screen applies it).
  static Map<String, dynamic> invoiceSettingsData = {};

  /// GET returns records.
  static List<Map<String, dynamic>> returns = [];

  static bool _partiesFromApi = false;
  static bool _accountsFromApi = false;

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
    categoryRecords = [];
    settings = {};
    invoiceSettingsData = {};
    returns = [];
    _partiesFromApi = false;
    _accountsFromApi = false;
    loadedOnce = false;
    lastError = null;
    _bump();
  }

  /// Load all API modules. Partial failures keep other modules and set
  /// [lastError] (shown by home screen); never falls back to fake data.
  /// Optional newer modules (parties/accounts/settings/...) fail
  /// silently so an older backend does not spam errors.
  static Future<void> refresh() async {
    if (loading) return;
    loading = true;
    _bump();
    final errors = <String>[];
    Future<dynamic> safe(String route, {bool core = true}) async {
      try {
        return await ApiService.get(route);
      } on ApiException catch (e) {
        if (core) errors.add(e.message);
        return null;
      }
    }

    /// Paginated list fetch: limit/offset until total reached (max 10
    /// pages of 500). Falls back to a plain GET shape transparently.
    Future<List<Map<String, dynamic>>?> safeList(
      String route,
      List<String> keys, {
      bool core = true,
    }) async {
      try {
        final all = <Map<String, dynamic>>[];
        var offset = 0;
        for (var page = 0; page < 10; page++) {
          final res = await ApiService.get(
            route,
            query: {'limit': '500', 'offset': '$offset'},
          );
          final batch = ApiService.listOf(res, keys);
          all.addAll(batch);
          final total = ApiService.totalOf(res);
          offset += batch.length;
          if (batch.isEmpty || total == null || offset >= total) break;
        }
        return all;
      } on ApiException catch (e) {
        if (core) errors.add(e.message);
        return null;
      }
    }

    final results = await Future.wait([
      safe('dashboard'),
      safeList('products', ['products']),
      safeList('categories', ['categories']),
      safeList('orders', ['orders']),
      safeList('cashbook', ['cashbook', 'entries', 'transactions']),
      safeList('purchases', ['purchases']),
      safeList('staff', ['staff', 'staffs'], core: false),
      safeList('parties', ['parties'], core: false),
      safeList('accounts', ['accounts'], core: false),
      safe('settings', core: false),
      safe('invoice-settings', core: false),
      safeList('returns', ['returns'], core: false),
    ]);
    if (results[0] != null) {
      dashboard = ApiService.mapOf(results[0], ['dashboard', 'summary']);
    }
    if (results[2] != null) _parseCategories(results[2]);
    if (results[1] != null) {
      products = (results[1] as List<Map<String, dynamic>>)
          .map(_productFromApi)
          .toList();
    }
    if (results[3] != null) _parseOrders(results[3]);
    if (results[4] != null) _parseCashbook(results[4]);
    if (results[5] != null) {
      purchases = results[5] as List<Map<String, dynamic>>;
    }
    if (results[6] != null) {
      staffMembers = (results[6] as List<Map<String, dynamic>>)
          .map(
            (m) => StaffMember(
              id: apiStr(m, ['id']),
              name: apiStr(m, ['name']),
              role: apiStr(m, ['role'], 'Salesman'),
              permissionsSummary: apiStr(m, [
                'permissions',
                'permission',
                'permissions_summary',
                'note',
              ]),
              phone: apiStr(m, ['phone', 'mobile']),
              salary: apiNum(m, ['salary', 'monthly_salary']),
            ),
          )
          .toList();
    }
    if (results[9] != null) {
      settings = ApiService.mapOf(results[9], ['settings']);
    }
    if (results[10] != null) {
      invoiceSettingsData = ApiService.mapOf(results[10], [
        'invoice_settings',
        'settings',
      ]);
    }
    if (results[11] != null) {
      returns = results[11] as List<Map<String, dynamic>>;
    }
    _partiesFromApi = results[7] != null;
    if (_partiesFromApi) {
      _parseParties(results[7] as List<Map<String, dynamic>>);
    } else {
      _deriveParties();
    }
    _accountsFromApi = results[8] != null;
    if (_accountsFromApi) {
      _parseAccounts(results[8] as List<Map<String, dynamic>>);
    } else {
      _deriveAccounts();
    }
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

  // ---- settings getters (real API values only, '' when absent) ----
  static String get supportWhatsapp => apiStr(settings, [
    'support_whatsapp',
    'whatsapp',
    'support_phone',
    'whatsapp_number',
  ]);
  static String get supportEmail =>
      apiStr(settings, ['support_email', 'email', 'contact_email']);
  static String get storeUrl => apiStr(settings, [
    'store_url',
    'shop_url',
    'online_store_url',
    'store_link',
  ]);
  static bool? get storeOnline {
    final v =
        settings['store_online'] ?? settings['is_online'] ?? settings['online'];
    if (v == null) return null;
    return v == true || v == 1 || v == '1' || v == 'true';
  }

  static void _parseCategories(dynamic res) {
    final raw = res is List<Map<String, dynamic>>
        ? res
        : ApiService.listOf(res, ['categories']);
    categoryRecords = raw;
    categories = [];
    _categoryIds.clear();
    for (final m in raw) {
      final name = apiStr(m, ['name', 'title']);
      if (name.isEmpty) continue;
      final type = apiStr(m, ['type', 'category_type']).toLowerCase();
      // Income/expense/supplier categories are not product categories.
      if (type == 'income' || type == 'expense' || type == 'supplier') continue;
      if (!categories.contains(name)) categories.add(name);
      final id = apiStr(m, ['id']);
      if (id.isNotEmpty) _categoryIds[name] = id;
    }
  }

  static String categoryIdFor(String name) => _categoryIds[name] ?? '';

  /// API category records filtered by type ('product', 'supplier', 'expense', 'income').
  static List<Map<String, dynamic>> categoriesOfType(String type) =>
      categoryRecords.where((m) {
        if (apiStr(m, ['name', 'title']).isEmpty) return false;
        final t = apiStr(m, ['type', 'category_type']).toLowerCase();
        final bn = apiStr(m, ['name_bn']).toLowerCase();
        if (type == 'product') {
          return t == 'product' ||
              (t.isEmpty &&
                  bn != 'income' &&
                  bn != 'expense' &&
                  bn != 'supplier');
        }
        return t == type || bn == type;
      }).toList();

  /// Local active/inactive overrides keyed by category id so toggles
  /// always reflect immediately even if the backend omits `is_active`.
  static final Map<String, bool> _categoryActiveOverrides = {};

  static bool categoryIsActive(Map<String, dynamic> m) {
    final id = apiStr(m, ['id']);
    if (id.isNotEmpty && _categoryActiveOverrides.containsKey(id)) {
      return _categoryActiveOverrides[id]!;
    }
    final status = apiStr(m, ['status']).toLowerCase();
    if (status.isNotEmpty) {
      return status == 'active' || status == '1' || status == 'true';
    }
    final v = m['is_active'] ?? m['active'] ?? m['enabled'];
    return v != 0 && v != false && v != '0' && v != 'false';
  }

  static List<String> get expenseCategoryNames =>
      categoriesOfType('expense')
          .where(categoryIsActive)
          .map((m) => apiStr(m, ['name', 'title']))
          .toList();
  static List<String> get incomeCategoryNames =>
      categoriesOfType('income')
          .where(categoryIsActive)
          .map((m) => apiStr(m, ['name', 'title']))
          .toList();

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
    final imageUrl = apiStr(m, ['image_url', 'image', 'photo_url']);
    return BusinessProduct(
      id: apiStr(m, ['id', 'product_id']),
      name: name,
      sku: apiStr(m, ['sku', 'barcode'], ''),
      category: category.isEmpty ? 'নিত্যপণ্য' : category,
      unit: apiStr(m, ['unit'], 'পিস'),
      stock: apiNum(m, ['stock', 'qty', 'quantity', 'stock_qty']),
      branch2Stock: 0,
      // API canonical: cost_price / price; aliases buy_price/sell_price.
      buyPrice: apiNum(m, [
        'cost_price',
        'buy_price',
        'purchase_price',
        'buyPrice',
      ]),
      sellPrice: apiNum(m, ['price', 'sell_price', 'sale_price', 'sellPrice']),
      warranty: apiStr(m, ['warranty'], 'প্রযোজ্য নয়'),
      isActive: m['is_active'] != 0 && m['is_active'] != false,
      minAlertStock: apiNum(m, ['min_stock', 'alert_stock'], 5).round(),
      imageAsset: imageUrl.startsWith('http')
          ? imageUrl
          : defaultImageForProduct(name, category),
      expiryDate: apiStr(m, ['expiry_date', 'expiry']),
      batchNo: apiStr(m, ['batch_no', 'batch']),
      size: apiStr(m, ['size']),
      color: apiStr(m, ['color']),
      brand: apiStr(m, ['brand']),
      shade: apiStr(m, ['shade']),
      weight: apiStr(m, ['weight']),
      barcode: apiStr(m, ['barcode', 'sku']),
      imageUrl: imageUrl,
      categoryId: apiStr(m, ['category_id']),
      supplierId: apiStr(m, ['supplier_id']),
      supplierName: apiStr(m, ['supplier_name', 'supplier']),
      sizeStock: BusinessProduct.parseSizeStock(m['size_stock']),
    );
  }

  static String _orderSource(Map<String, dynamic> m) {
    final raw = apiStr(m, [
      'source',
      'channel',
      'order_type',
      'type',
      'platform',
    ]).toLowerCase();
    if (raw.contains('online') ||
        raw.contains('marketplace') ||
        raw.contains('ecommerce') ||
        raw.contains('e-commerce')) {
      return 'online';
    }
    if (raw.contains('pos') ||
        raw.contains('offline') ||
        raw.contains('shop')) {
      return 'pos';
    }
    return '';
  }

  static void _parseOrders(dynamic res) {
    final raw = res is List<Map<String, dynamic>>
        ? res
        : ApiService.listOf(res, ['orders']);
    invoices = [];
    orders = [];
    for (final m in raw) {
      final itemsRaw = m['items'] is List ? m['items'] as List : const [];
      final items = itemsRaw.whereType<Map>().map((e) {
        final im = e.map((k, v) => MapEntry(k.toString(), v));
        return <String, dynamic>{
          'id': apiStr(im, ['product_id', 'id']),
          'name': apiStr(im, ['name', 'product_name', 'title']),
          'price': apiNum(im, ['price', 'sell_price', 'unit_price']),
          'cost': apiNum(im, ['cost', 'cost_price', 'buy_price']),
          'qty': apiNum(im, ['qty', 'quantity'], 1),
          'unit': apiStr(im, ['unit'], 'পিস'),
          if (apiStr(im, ['size']).isNotEmpty) 'size': apiStr(im, ['size']),
        };
      }).toList();
      final itemsSubtotal = items.fold(
        0.0,
        (sum, i) => sum + (i['price'] as double) * (i['qty'] as double),
      );
      final total = apiNum(m, ['total', 'total_amount', 'grand_total']);
      final paid = apiNum(m, ['paid', 'paid_amount']);
      final due = m.containsKey('due') || m.containsKey('due_amount')
          ? apiNum(m, ['due', 'due_amount'])
          : Calc.due(total: total, paid: paid);
      final statusRaw = apiStr(m, ['status']);
      final source = _orderSource(m);
      final inv = BusinessSaleInvoice(
        invoiceNo: apiStr(m, ['invoice_no', 'order_no', 'id']),
        customerName: apiStr(m, ['customer_name', 'customer'], 'সাধারণ ক্রেতা'),
        customerPhone: _cleanPhone(
          apiStr(m, ['customer_mobile', 'customer_phone', 'mobile', 'phone']),
        ),
        items: items,
        subtotal: apiNum(m, [
          'subtotal',
        ], itemsSubtotal > 0 ? itemsSubtotal : total),
        discount: apiNum(m, ['discount']),
        deliveryCharge: apiNum(m, ['delivery_charge', 'delivery']),
        vatAmount: apiNum(m, ['vat_amount', 'vat']),
        total: total,
        paidAmount: Calc.keptPaid(total: total, paid: paid),
        dueAmount: due,
        paymentMethod: apiStr(m, ['payment_method', 'method'], 'ক্যাশ'),
        date: apiDate(m, ['created_at', 'date', 'order_date']),
        status: statusRaw,
        source: source,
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
          status: _orderStatus(statusRaw),
          source: source,
          rawStatus: statusRaw,
          date: inv.date,
          customerPhone: inv.customerPhone,
        ),
      );
    }
  }

  /// Placeholder numbers are never treated as a real phone.
  static String _cleanPhone(String phone) {
    final p = phone.trim();
    if (p.isEmpty || p.contains('X') || p.contains('x')) return '';
    if (p == '01700000000' || p == '00000000000') return '';
    return p;
  }

  static OrderStatus _orderStatus(String s) {
    final v = s.toLowerCase();
    if (v.contains('cancel') || v.contains('বাতিল')) {
      return OrderStatus.cancelled;
    }
    switch (v) {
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
    final raw = res is List<Map<String, dynamic>>
        ? res
        : ApiService.listOf(res, ['cashbook', 'entries', 'transactions']);
    transactions = raw.map((m) {
      final typeRaw = apiStr(m, [
        'type',
        'entry_type',
        'direction',
      ]).toLowerCase().trim();
      // Canonical API: income/expense; legacy alias: in/out.
      final isIn =
          typeRaw == 'in' ||
          typeRaw == 'income' ||
          typeRaw == 'credit' ||
          typeRaw.contains('আয়') ||
          typeRaw.contains('জমা');
      final cat = apiStr(m, ['category']);
      final title = apiStr(m, [
        'title',
        'name',
        'customer_name',
        'category',
      ], isIn ? 'আয়' : 'খরচ');
      final note = apiStr(m, ['note', 'description', 'details']);
      return LedgerTransaction(
        id: apiStr(m, [
          'id',
        ], 'CB-${apiDate(m, ['created_at', 'date']).millisecondsSinceEpoch}'),
        customerName: title,
        amount: apiNum(m, ['amount']).abs(),
        type: cat.contains('উত্তোলন') || typeRaw.contains('drawing')
            ? TransactionType.drawings
            : (isIn ? TransactionType.cashIn : TransactionType.dueOut),
        note: note.isNotEmpty ? note : cat,
        accountType: _accountTypeOf(
          apiStr(m, ['account_type', 'payment_method', 'method', 'account']),
        ),
        branchName: activeOutletName,
        timestamp: apiDate(m, ['date', 'created_at', 'entry_date']),
        category: cat,
        accountId: apiStr(m, ['account_id']).isEmpty
            ? null
            : apiStr(m, ['account_id']),
        partyId: apiStr(m, ['party_id']).isEmpty
            ? null
            : apiStr(m, ['party_id']),
      );
    }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  /// Parties from GET parties. due_balance: customer positive (owes
  /// shop), supplier stored negative internally (shop owes supplier).
  static void _parseParties(List<Map<String, dynamic>> raw) {
    parties = raw
        .map((m) {
          final type = apiStr(m, [
            'type',
            'party_type',
          ], 'customer').toLowerCase();
          final isSupplier = type.contains('supplier');
          var due = apiNum(m, [
            'due_balance',
            'due',
            'balance',
            'opening_due',
            'payable',
            'receivable',
          ]);
          if (isSupplier && due > 0) due = -due;
          if (!isSupplier && due < 0) due = due.abs();
          return BusinessParty(
            id: apiStr(m, ['id', 'party_id']),
            type: isSupplier ? 'supplier' : 'customer',
            name: apiStr(m, ['name', 'title']),
            phone: _cleanPhone(apiStr(m, ['phone', 'mobile'])),
            address: apiStr(m, ['address']).isEmpty
                ? null
                : apiStr(m, ['address']),
            dueBalance: due,
          );
        })
        .where((p) => p.name.isNotEmpty)
        .toList();
  }

  /// Accounts from GET accounts. Balance: API value when the key is
  /// present; otherwise derived from cashbook (by account_id, else by
  /// type when it is the only account of that type) so bank/MFS do
  /// not sit at a fake 0.
  static void _parseAccounts(List<Map<String, dynamic>> raw) {
    if (raw.isEmpty) {
      _deriveAccounts();
      return;
    }
    double cashbookSum(bool Function(LedgerTransaction) test) =>
        Calc.cashBalance(
          ins: transactions
              .where((t) => test(t) && t.type == TransactionType.cashIn)
              .map((t) => t.amount),
          outs: transactions
              .where((t) => test(t) && t.type != TransactionType.cashIn)
              .map((t) => t.amount),
        );
    final typeCounts = <String, int>{};
    for (final m in raw) {
      final t = _accountTypeOf(apiStr(m, ['type', 'account_type']));
      typeCounts[t] = (typeCounts[t] ?? 0) + 1;
    }
    accounts = raw.map((m) {
      final id = apiStr(m, ['id', 'account_id']);
      final type = _accountTypeOf(apiStr(m, ['type', 'account_type']));
      final hasBalance =
          m.containsKey('balance') || m.containsKey('current_balance');
      var balance = apiNum(m, ['balance', 'current_balance']);
      if (!hasBalance) {
        balance = cashbookSum(
          (t) =>
              t.accountId == id ||
              (t.accountId == null &&
                  t.accountType == type &&
                  (typeCounts[type] ?? 0) == 1),
        );
        // Dashboard per-type balance wins for a single account of type.
        if ((typeCounts[type] ?? 0) == 1 && dashboard.isNotEmpty) {
          final keys = type == 'bank'
              ? ['bank_balance']
              : type == 'mfs'
              ? ['mfs_balance', 'mobile_banking']
              : ['cash_balance'];
          if (keys.any(dashboard.containsKey)) {
            balance = apiNum(dashboard, keys, balance);
          }
        }
      }
      return PaymentAccount(
        id: id,
        name: apiStr(m, ['name', 'title'], accountTypeLabel(type)),
        type: type,
        provider: apiStr(m, ['provider', 'bank_name', 'operator']).isEmpty
            ? null
            : apiStr(m, ['provider', 'bank_name', 'operator']),
        accountNumber: apiStr(m, ['account_number', 'number', 'mobile']).isEmpty
            ? null
            : apiStr(m, ['account_number', 'number', 'mobile']),
        balance: balance,
      );
    }).toList();
    if (!accounts.any((a) => a.type == 'cash')) {
      final derivedCash = cashbookSum((t) => t.accountType == 'cash');
      final cashBal = dashboard.containsKey('cash_balance')
          ? apiNum(dashboard, ['cash_balance'], derivedCash)
          : derivedCash;
      accounts.insert(
        0,
        PaymentAccount(
          id: 'cash',
          name: 'ক্যাশ (হাতে নগদ)',
          type: 'cash',
          balance: cashBal,
        ),
      );
    }
  }

  /// Dena-pawna parties derived from real order/purchase dues
  /// (no parties endpoint in contract — read-only list).
  static void _deriveParties() {
    final byKey = <String, BusinessParty>{};
    for (final inv in invoices) {
      if (inv.isCancelled || inv.dueAmount <= 0) continue;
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

  /// Non-cancelled invoices — the only ones that count as sales.
  static List<BusinessSaleInvoice> get activeInvoices =>
      invoices.where((i) => !i.isCancelled).toList();

  /// Orders the API actually marked online. POS orders are NOT online.
  static List<OnlineOrder> get onlineOrders =>
      orders.where((o) => o.isOnline && !o.isCancelled).toList();

  static bool _isTransfer(LedgerTransaction t) =>
      t.category.contains('ট্রান্সফার') ||
      t.category.toLowerCase().contains('transfer');

  /// Cashbook rows that count as income/expense (transfers between own
  /// accounts are neither).
  static bool countsAsFlow(LedgerTransaction t) => !_isTransfer(t);

  static double get cashInToday => transactions
      .where(
        (t) =>
            t.type == TransactionType.cashIn &&
            countsAsFlow(t) &&
            _isSameDay(t.timestamp, DateTime.now()),
      )
      .fold(0.0, (s, t) => s + t.amount);

  static double get cashOutToday => transactions
      .where(
        (t) =>
            t.type != TransactionType.cashIn &&
            countsAsFlow(t) &&
            _isSameDay(t.timestamp, DateTime.now()),
      )
      .fold(0.0, (s, t) => s + t.amount);

  /// Today's billed sales (order totals, cancelled excluded).
  static double get salesToday => activeInvoices
      .where((i) => _isSameDay(i.date, DateTime.now()))
      .fold(0.0, (s, i) => s + i.total);

  /// Dashboard value only when a *monthly* key is actually present —
  /// all-time keys (sales/total_sales/income) must not pose as monthly.
  static double _dashMonthly(List<String> keys, double computed) {
    if (dashboard.isEmpty) return computed;
    if (!keys.any(dashboard.containsKey)) return computed;
    return apiNum(dashboard, keys, computed);
  }

  static double _dashOr(List<String> keys, double computed) =>
      dashboard.isEmpty ? computed : apiNum(dashboard, keys, computed);

  /// This month's cash receipts (cashbook in, transfers excluded).
  static double get monthlyIncome => _dashMonthly(
    ['monthly_income', 'month_income'],
    transactions
        .where(
          (t) =>
              t.type == TransactionType.cashIn &&
              countsAsFlow(t) &&
              _isThisMonth(t.timestamp),
        )
        .fold(0.0, (s, t) => s + t.amount),
  );

  /// This month's billed sales (non-cancelled order totals).
  static double get monthlySales => _dashMonthly(
    ['monthly_sales', 'month_sales'],
    activeInvoices
        .where((i) => _isThisMonth(i.date))
        .fold(0.0, (s, i) => s + i.total),
  );

  /// This month's cash out (expenses + purchase payments, transfers
  /// and owner drawings excluded).
  static double get monthlyExpenses => _dashMonthly(
    ['monthly_expenses', 'month_expenses'],
    transactions
        .where(
          (t) =>
              t.type == TransactionType.dueOut &&
              countsAsFlow(t) &&
              _isThisMonth(t.timestamp),
        )
        .fold(0.0, (s, t) => s + t.amount),
  );

  /// Strict income check: ONLY pure cash-in entries (never expenses, drawings, or transfers).
  static bool isStrictIncome(LedgerTransaction t) =>
      t.type == TransactionType.cashIn && countsAsFlow(t);

  /// Strict expense check: ONLY pure expense/purchase-out entries (never income, drawings, or transfers).
  static bool isStrictExpense(LedgerTransaction t) =>
      t.type == TransactionType.dueOut && countsAsFlow(t);

  /// Strict sales transaction check: ONLY sale receipts (never expenses, purchases, or due collections).
  static bool isStrictSaleTransaction(LedgerTransaction t) =>
      t.type == TransactionType.cashIn &&
      countsAsFlow(t) &&
      !t.customerName.contains('আদায়') &&
      !t.category.contains('আদায়') &&
      !t.category.toLowerCase().contains('collection');

  // ---- Home period filter (আজ/গতকাল/৭ দিন/এই মাস/সব/কাস্টম তারিখ) ----
  static bool inPeriod(
    DateTime t,
    String period, [
    DateTime? now,
    DateTime? startDate,
    DateTime? endDate,
  ]) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    switch (period) {
      case 'today':
        return !t.isBefore(today) &&
            t.isBefore(today.add(const Duration(days: 1)));
      case 'yesterday':
        final y = today.subtract(const Duration(days: 1));
        return !t.isBefore(y) && t.isBefore(today);
      case 'week':
        return !t.isBefore(today.subtract(const Duration(days: 6))) &&
            t.isBefore(today.add(const Duration(days: 1)));
      case 'month':
        return t.year == n.year && t.month == n.month;
      case 'custom':
        if (startDate == null || endDate == null) return true;
        final s = DateTime(startDate.year, startDate.month, startDate.day);
        final e = DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          23,
          59,
          59,
        );
        return !t.isBefore(s) && !t.isAfter(e);
      default: // all
        return true;
    }
  }

  static double incomeForPeriod(
    String period, {
    DateTime? startDate,
    DateTime? endDate,
  }) => transactions
      .where(
        (t) =>
            isStrictIncome(t) &&
            inPeriod(t.timestamp, period, null, startDate, endDate),
      )
      .fold(0.0, (s, t) => s + t.amount);

  static double expenseForPeriod(
    String period, {
    DateTime? startDate,
    DateTime? endDate,
  }) => transactions
      .where(
        (t) =>
            isOperatingExpense(t) &&
            inPeriod(t.timestamp, period, null, startDate, endDate),
      )
      .fold(0.0, (s, t) => s + t.amount);

  static DateTime _purchaseDate(Map<String, dynamic> p) {
    final raw = (p['date'] ?? p['created_at'] ?? p['purchase_date'] ?? '')
        .toString();
    return DateTime.tryParse(raw) ?? DateTime.now();
  }

  static double purchasesForPeriod(
    String period, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (purchases.isNotEmpty) {
      return purchases
          .where(
            (p) => inPeriod(_purchaseDate(p), period, null, startDate, endDate),
          )
          .fold(
            0.0,
            (s, p) => s + apiNum(p, ['total', 'total_amount', 'amount'], 0),
          );
    }
    return transactions
        .where(
          (t) =>
              isStrictExpense(t) &&
              !isOperatingExpense(t) &&
              inPeriod(t.timestamp, period, null, startDate, endDate),
        )
        .fold(0.0, (s, t) => s + t.amount);
  }

  static int purchaseCountForPeriod(
    String period, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (purchases.isNotEmpty) {
      return purchases
          .where(
            (p) => inPeriod(_purchaseDate(p), period, null, startDate, endDate),
          )
          .length;
    }
    return transactions
        .where(
          (t) =>
              isStrictExpense(t) &&
              !isOperatingExpense(t) &&
              inPeriod(t.timestamp, period, null, startDate, endDate),
        )
        .length;
  }

  /// Strict Net Profit (নিট আয়) for the selected period:
  /// (Sales Revenue - COGS - Delivery + True Other Income) - Operating Expenses.
  /// Principal due collections (বাকি আদায়) are never counted as profit.
  static double netProfitForPeriod(
    String period, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final periodInvs = activeInvoices
        .where((i) => inPeriod(i.date, period, null, startDate, endDate))
        .toList();
    final periodTxs = transactions
        .where((t) => inPeriod(t.timestamp, period, null, startDate, endDate))
        .toList();

    final rev = revenueFor(periodInvs);
    final cogs = cogsFor(periodInvs);
    final deliv = periodInvs.fold(0.0, (s, i) => s + i.deliveryCharge);
    final salesProfit = rev - cogs - deliv;

    final otherIncome = periodTxs
        .where((t) {
          if (!isStrictIncome(t)) return false;
          final txt = '${t.category} ${t.customerName} ${t.note}'.toLowerCase();
          if (txt.contains('বিক্র') ||
              txt.contains('sale') ||
              txt.contains('pos') ||
              txt.contains('আদায়') ||
              txt.contains('আদায়') ||
              txt.contains('বাকি') ||
              txt.contains('collection') ||
              txt.contains('due') ||
              txt.contains('জমা') ||
              t.id.startsWith('INV-')) {
            return false;
          }
          return true;
        })
        .fold(0.0, (s, t) => s + t.amount);

    final opex = periodTxs
        .where(isOperatingExpense)
        .fold(0.0, (s, t) => s + t.amount);

    return (salesProfit + otherIncome) - opex;
  }

  static double salesForPeriod(
    String period, {
    DateTime? startDate,
    DateTime? endDate,
  }) => activeInvoices
      .where((i) => inPeriod(i.date, period, null, startDate, endDate))
      .fold(0.0, (s, i) => s + i.total);

  static int invoiceCountForPeriod(
    String period, {
    DateTime? startDate,
    DateTime? endDate,
  }) => activeInvoices
      .where((i) => inPeriod(i.date, period, null, startDate, endDate))
      .length;

  /// COGS for invoices: item cost from API when present, else matched
  /// product buy price (by id, then name). Unmatched items cost 0.
  static double cogsFor(Iterable<BusinessSaleInvoice> invs) {
    var cogs = 0.0;
    for (final inv in invs) {
      if (inv.isCancelled) continue;
      for (final item in inv.items) {
        final qty = (item['qty'] as num?)?.toDouble() ?? 0;
        var cost = (item['cost'] as num?)?.toDouble() ?? 0;
        if (cost <= 0) {
          final idx = products.indexWhere(
            (p) =>
                p.id == item['id']?.toString() ||
                (item['name'] != null && p.name == item['name']),
          );
          if (idx != -1) cost = products[idx].buyPrice;
        }
        cogs += cost * qty;
      }
    }
    return cogs;
  }

  /// Revenue (subtotal - discount) for non-cancelled invoices.
  static double revenueFor(Iterable<BusinessSaleInvoice> invs) => invs
      .where((i) => !i.isCancelled)
      .fold(0.0, (s, i) => s + (i.subtotal - i.discount));

  /// Operating expenses from cashbook rows: excludes transfers,
  /// drawings, purchase/supplier payments and cash-closing
  /// adjustments (those are not P&L operating expense; COGS covers
  /// goods cost separately).
  static bool isOperatingExpense(LedgerTransaction t) {
    if (t.type != TransactionType.dueOut || _isTransfer(t)) return false;
    final c = '${t.category} ${t.customerName}';
    if (c.contains('ক্রয়') ||
        c.contains('সাপ্লায়ার') ||
        c.contains('ক্যাশ ক্লোজিং') ||
        c.contains('ঘাটতি') ||
        c.toLowerCase().contains('purchase') ||
        c.toLowerCase().contains('supplier')) {
      return false;
    }
    return true;
  }

  /// Real category breakdown (no percentage splits).
  static Map<String, double> categoryTotals(Iterable<LedgerTransaction> txs) {
    final out = <String, double>{};
    for (final t in txs) {
      final key = t.category.isNotEmpty ? t.category : t.customerName;
      out[key] = (out[key] ?? 0) + t.amount;
    }
    return out;
  }

  /// Net profit = revenue - COGS - operating expenses (this month).
  static double get netProfit {
    if (dashboard.isNotEmpty &&
        (dashboard.containsKey('monthly_net_profit') ||
            dashboard.containsKey('month_profit'))) {
      return apiNum(dashboard, ['monthly_net_profit', 'month_profit']);
    }
    final monthInvs = activeInvoices.where((i) => _isThisMonth(i.date));
    final opex = transactions
        .where((t) => isOperatingExpense(t) && _isThisMonth(t.timestamp))
        .fold(0.0, (s, t) => s + t.amount);
    return Calc.netProfit(
      revenue: revenueFor(monthInvs),
      costOfGoods: cogsFor(monthInvs),
      expenses: opex,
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

  // Online settlement: ONLY orders the API marked online, and only a
  // commission figure the API actually returned. No fake splits.
  static bool get hasOnlineData => onlineOrders.isNotEmpty;
  static double get priyodealSettlementGross => onlineOrders
      .where((o) => o.status == OrderStatus.completed)
      .fold(0.0, (s, o) => s + o.totalAmount);
  static double get priyodealSettlementCommission =>
      dashboard.containsKey('settlement_commission') ||
          dashboard.containsKey('commission')
      ? apiNum(dashboard, ['settlement_commission', 'commission'])
      : 0;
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

  /// Converts integer digits to Bangla digits WITHOUT thousand commas (e.g. years: ২০২৬).
  static String toBnDigits(num val) {
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    final s = val.round().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final idx = en.indexOf(s[i]);
      buf.write(idx >= 0 ? bn[idx] : s[i]);
    }
    return buf.toString();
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
    return '${toBnDigits(dt.day)} ${months[dt.month - 1]} ${toBnDigits(dt.year)}';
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

  static String _dateStr(DateTime? d) {
    final v = d ?? DateTime.now();
    return '${v.year.toString().padLeft(4, '0')}-'
        '${v.month.toString().padLeft(2, '0')}-'
        '${v.day.toString().padLeft(2, '0')}';
  }

  /// Canonical cashbook body: income/expense + all alias fields the
  /// API accepts (account_type/payment_method, date, title/category).
  static Map<String, dynamic> _cashbookBody({
    required bool isIncome,
    required String title,
    required String category,
    required double amount,
    required String accountType,
    String? accountId,
    String note = '',
    DateTime? date,
    String? partyId,
  }) => {
    'type': isIncome ? 'income' : 'expense',
    'title': title,
    'category': category,
    'amount': amount,
    'account_type': accountType,
    'payment_method': accountType,
    if (accountId != null && accountId.isNotEmpty)
      'account_id': int.tryParse(accountId) ?? accountId,
    'note': note,
    'date': _dateStr(date),
    if (partyId != null && partyId.isNotEmpty)
      'party_id': int.tryParse(partyId) ?? partyId,
  };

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
    String? idempotencyKey,
  }) async {
    final phone = _cleanPhone(customerPhone);
    // Direct-amount sale (no cart items): orders require a real
    // product_id server-side, so record it as a real cashbook income
    // (+ party credit for any due) instead of failing / faking an order.
    if (items.isEmpty && subtotal > 0) {
      return _directAmountSale(
        customerName: customerName,
        phone: phone,
        subtotal: subtotal,
        discount: discount,
        deliveryCharge: deliveryCharge,
        vatAmount: vatAmount,
        total: total,
        paidAmount: paidAmount,
        dueAmount: dueAmount,
        paymentMethod: paymentMethod,
        accountType: accountType,
        accountId: accountId,
      );
    }
    final effectiveItems = items;
    final apiItems = effectiveItems
        .map(
          (i) => {
            'product_id':
                int.tryParse(i['id']?.toString() ?? '') ??
                (i['id']?.toString().isNotEmpty == true
                    ? i['id']?.toString()
                    : null),
            'name': (i['name'] ?? '').toString(),
            'qty': (i['qty'] as num?)?.toDouble() ?? 1,
            // Custom POS price must reach the server (both aliases).
            'price': (i['price'] as num?)?.toDouble(),
            'sell_price': (i['price'] as num?)?.toDouble(),
            'unit': (i['unit'] ?? 'পিস').toString(),
            // Garments size chosen at POS; server requires it when
            // the product carries size-wise stock.
            if ((i['size']?.toString().trim() ?? '').isNotEmpty)
              'size': i['size'].toString().trim(),
          },
        )
        .toList();
    final res = await ApiService.post('orders', {
      'items': apiItems,
      'subtotal': subtotal,
      'total': total,
      'paid': paidAmount,
      'due': dueAmount,
      'discount': discount,
      'delivery_charge': deliveryCharge,
      'vat': vatAmount,
      'vat_amount': vatAmount,
      'customer_name': customerName,
      'customer_mobile': phone,
      'customer_phone': phone,
      // mfs/bank/cash — backend accepts mfs now; label kept separately.
      'payment_method': accountType,
      'account_type': accountType,
      'payment_label': paymentMethod,
      if (accountId != null && accountId.isNotEmpty)
        'account_id': int.tryParse(accountId) ?? accountId,
      'source': 'pos',
      'idempotency_key':
          idempotencyKey ?? 'pos-${DateTime.now().microsecondsSinceEpoch}',
    });
    final order = ApiService.mapOf(res, ['order']);
    final serverTotal = apiNum(order, ['total', 'total_amount'], total);
    final serverDue =
        order.containsKey('due') || order.containsKey('due_amount')
        ? apiNum(order, ['due', 'due_amount'])
        : Calc.due(total: serverTotal, paid: paidAmount);
    final serverItems = order['items'] is List
        ? (order['items'] as List).whereType<Map>().map((e) {
            final im = e.map((k, v) => MapEntry(k.toString(), v));
            return <String, dynamic>{
              'id': apiStr(im, ['product_id', 'id']),
              'name': apiStr(im, ['name', 'product_name']),
              'price': apiNum(im, ['price', 'sell_price', 'unit_price']),
              'cost': apiNum(im, ['cost', 'cost_price', 'buy_price']),
              'qty': apiNum(im, ['qty', 'quantity'], 1),
              'unit': apiStr(im, ['unit'], 'পিস'),
              if (apiStr(im, ['size']).isNotEmpty) 'size': apiStr(im, ['size']),
            };
          }).toList()
        : effectiveItems;
    final invoice = BusinessSaleInvoice(
      invoiceNo: apiStr(order, [
        'invoice_no',
        'order_no',
        'id',
      ], 'INV-${DateTime.now().millisecondsSinceEpoch}'),
      customerName: customerName,
      customerPhone: phone,
      items: serverItems.isNotEmpty ? serverItems : effectiveItems,
      subtotal: subtotal,
      discount: discount,
      deliveryCharge: deliveryCharge,
      vatAmount: vatAmount,
      total: serverTotal,
      paidAmount: Calc.keptPaid(total: serverTotal, paid: paidAmount),
      dueAmount: serverDue,
      paymentMethod: paymentMethod,
      date: DateTime.now(),
      status: apiStr(order, ['status']),
      source: 'pos',
    );
    await refresh();
    return invoice;
  }

  static Future<BusinessSaleInvoice> _directAmountSale({
    required String customerName,
    required String phone,
    required double subtotal,
    required double discount,
    required double deliveryCharge,
    required double vatAmount,
    required double total,
    required double paidAmount,
    required double dueAmount,
    required String paymentMethod,
    required String accountType,
    String? accountId,
  }) async {
    BusinessParty? party;
    if (dueAmount > 0) {
      for (final p in parties) {
        if (p.type == 'customer' &&
            ((phone.isNotEmpty && p.phone == phone) ||
                p.name == customerName)) {
          party = p;
          break;
        }
      }
      if (party == null || !_isServerPartyId(party.id)) {
        throw ApiException(
          'বাকি সরাসরি বিক্রির জন্য আগে কাস্টমার যোগ করুন (সদস্য লিস্ট)',
        );
      }
    }
    if (paidAmount > 0) {
      await ApiService.post(
        'cashbook',
        _cashbookBody(
          isIncome: true,
          title: customerName.isNotEmpty ? customerName : 'সরাসরি বিক্রি',
          category: 'পণ্য বিক্রয় (নগদ)',
          amount: paidAmount,
          accountType: accountType,
          accountId: accountId,
          note: 'সরাসরি বিক্রি',
        ),
      );
    }
    if (dueAmount > 0 && party != null) {
      await ApiService.post('parties/credit', {
        'party_id': int.tryParse(party.id) ?? party.id,
        'id': int.tryParse(party.id) ?? party.id,
        'amount': dueAmount,
        'note': 'সরাসরি বিক্রি (বাকি)',
      });
    }
    final invoice = BusinessSaleInvoice(
      invoiceNo: 'CB-${DateTime.now().millisecondsSinceEpoch}',
      customerName: customerName,
      customerPhone: phone,
      items: [
        {
          'id': '',
          'name': 'সরাসরি বিক্রি',
          'price': subtotal,
          'qty': 1.0,
          'unit': 'পিস',
        },
      ],
      subtotal: subtotal,
      discount: discount,
      deliveryCharge: deliveryCharge,
      vatAmount: vatAmount,
      total: total,
      paidAmount: Calc.keptPaid(total: total, paid: paidAmount),
      dueAmount: dueAmount,
      paymentMethod: paymentMethod,
      date: DateTime.now(),
      source: 'pos',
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
              // Canonical cost/price + buy_price/sell_price aliases.
              'cost': (i['buyPrice'] as num?)?.toDouble() ?? 0,
              'cost_price': (i['buyPrice'] as num?)?.toDouble() ?? 0,
              'buy_price': (i['buyPrice'] as num?)?.toDouble() ?? 0,
              'price': (i['sellPrice'] as num?)?.toDouble() ?? 0,
              'sell_price': (i['sellPrice'] as num?)?.toDouble() ?? 0,
              'unit': (i['unit'] ?? 'পিস').toString(),
              'category': (i['category'] ?? '').toString(),
              // New garments product from the add-product form carries
              // size-wise quantities inside extra.
              if (BusinessProduct.parseSizeStock(
                (i['extra'] as Map?)?['size_stock'] ?? i['size_stock'],
              ).isNotEmpty)
                'size_stock': BusinessProduct.parseSizeStock(
                  (i['extra'] as Map?)?['size_stock'] ?? i['size_stock'],
                ),
            },
          )
          .toList();
      if (items.isEmpty && productId != null && qty > 0) {
        items.add({'product_id': productId, 'qty': qty});
      }
      await ApiService.post('purchases', {
        'supplier_id': int.tryParse(supplierId) ?? supplierId,
        'supplier_name': supplierName,
        'supplier_mobile': _cleanPhone(supplierMobile),
        'items': items,
        'total': totalAmount,
        'paid': paidAmount,
        'due': Calc.purchaseDue(total: totalAmount, paid: paidAmount),
        'payment_method': accountType,
        'account_type': accountType,
        if (accountId != null && accountId.isNotEmpty)
          'account_id': int.tryParse(accountId) ?? accountId,
        'date': _dateStr(null),
        'note': note,
      });
      await refresh();
    });
  }

  /// Expense entry -> POST cashbook (type expense, date+account sent).
  static Future<bool> addExpense({
    required String title,
    required double amount,
    required String accountType,
    String? accountId,
    required String note,
    bool isOwnerDrawing = false,
    DateTime? date,
    String? category,
  }) async {
    return _run(() async {
      await ApiService.post(
        'cashbook',
        _cashbookBody(
          isIncome: false,
          title: title,
          category: isOwnerDrawing ? 'মালিকের উত্তোলন' : (category ?? title),
          amount: amount,
          accountType: accountType,
          accountId: accountId,
          note: note,
          date: date,
        ),
      );
      await refresh();
    });
  }

  static Future<bool> addAccountEntry({
    required String accountType,
    required String title,
    required double amount,
    required bool isDeposit,
    String note = '',
    String? accountId,
    DateTime? date,
    String? category,
  }) async {
    return _run(() async {
      await ApiService.post(
        'cashbook',
        _cashbookBody(
          isIncome: isDeposit,
          title: title,
          category: category ?? title,
          amount: amount,
          accountType: accountType,
          accountId: accountId,
          note: note,
          date: date,
        ),
      );
      await refresh();
    });
  }

  /// Cashbook edit -> POST cashbook/update.
  static Future<bool> updateExpenseTransaction({
    required String txId,
    required String title,
    required double newAmount,
    required String newAccountType,
    required String note,
    String? category,
    DateTime? date,
  }) async {
    return _run(() async {
      await ApiService.post('cashbook/update', {
        'id': int.tryParse(txId) ?? txId,
        ..._cashbookBody(
          isIncome: false,
          title: title,
          category: category ?? title,
          amount: newAmount,
          accountType: newAccountType,
          note: note,
          date: date,
        ),
      });
      await refresh();
    });
  }

  /// Cashbook delete -> POST cashbook/delete.
  static Future<bool> deleteExpenseTransaction(String txId) async {
    return _run(() async {
      await ApiService.post('cashbook/delete', {
        'id': int.tryParse(txId) ?? txId,
      });
      await refresh();
    });
  }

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
        await ApiService.post(
          'cashbook',
          _cashbookBody(
            isIncome: false,
            title: 'মালিক নিল (ক্যাশ ক্লোজিং)',
            category: 'মালিকের উত্তোলন',
            amount: ownerDrawings,
            accountType: 'cash',
            note: note,
          ),
        );
      }
      if (diff != 0) {
        await ApiService.post(
          'cashbook',
          _cashbookBody(
            isIncome: diff > 0,
            title: diff > 0 ? 'ক্যাশ বেচা (সমন্বিত)' : 'ক্যাশবক্স ঘাটতি সমন্বয়',
            category: 'ক্যাশ ক্লোজিং',
            amount: diff.abs(),
            accountType: 'cash',
            note: note.isEmpty
                ? 'দৈনিক ক্যাশ মিলাই'
                : 'দৈনিক ক্যাশ মিলাই • $note',
          ),
        );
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

  /// Category create -> POST categories. [type]: '' (product) |
  /// 'income' | 'expense'.
  static Future<bool> addCategory(String cat, {String type = ''}) async {
    final trimmed = cat.trim();
    if (trimmed.isEmpty) return true;
    if (type.isEmpty && categories.contains(trimmed)) return true;
    return _run(() async {
      await ApiService.post('categories', {
        'name': trimmed,
        if (type.isNotEmpty) 'type': type,
        // Backend categories have no type column; name_bn carries the
        // category type marker so it survives a refresh.
        if (type == 'income' ||
            type == 'expense' ||
            type == 'supplier' ||
            type == 'product')
          'name_bn': type,
      });
      await refresh();
    });
  }

  /// Category rename / enable-disable -> POST categories/update.
  static Future<bool> updateCategory(
    String id, {
    String? name,
    bool? isActive,
    String? type,
  }) async {
    if (isActive != null && id.isNotEmpty) {
      _categoryActiveOverrides[id] = isActive;
      for (final rec in categoryRecords) {
        if (apiStr(rec, ['id']) == id) {
          rec['is_active'] = isActive ? 1 : 0;
          rec['status'] = isActive ? 'active' : 'inactive';
        }
      }
      revision.value++;
    }
    return _run(() async {
      await ApiService.post('categories/update', {
        'id': int.tryParse(id) ?? id,
        if (name != null) 'name': name.trim(),
        if (isActive != null) 'is_active': isActive ? 1 : 0,
        if (isActive != null) 'status': isActive ? 'active' : 'inactive',
        if (type != null && type.isNotEmpty) 'type': type,
        if (type == 'income' ||
            type == 'expense' ||
            type == 'supplier' ||
            type == 'product')
          'name_bn': type,
      });
      await refresh();
    });
  }

  /// Category delete -> POST categories/delete.
  static Future<bool> deleteCategory(String id) async {
    return _run(() async {
      await ApiService.post('categories/delete', {
        'id': int.tryParse(id) ?? id,
      });
      await refresh();
    });
  }

  /// Extra per-business product fields, only non-empty values sent.
  /// `size_stock` (garments M/L/XL/XXL quantities) passes through as a
  /// map; the server sets total stock = sum of sizes.
  static Map<String, dynamic> _productExtra(Map<String, dynamic>? extra) {
    if (extra == null) return {};
    final out = <String, dynamic>{};
    for (final k in const [
      'expiry_date',
      'batch_no',
      'size',
      'color',
      'brand',
      'shade',
      'weight',
      'barcode',
      'image_url',
      'supplier_id',
      'supplier_name',
    ]) {
      final v = extra[k]?.toString().trim() ?? '';
      if (v.isNotEmpty) out[k] = v;
    }
    final sizeStock = BusinessProduct.parseSizeStock(extra['size_stock']);
    if (sizeStock.isNotEmpty) out['size_stock'] = sizeStock;
    return out;
  }

  /// New product -> POST products (price/cost_price + aliases).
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
    Map<String, dynamic>? extra,
    int? minAlertStock,
  }) async {
    return _run(() async {
      final ex = _productExtra(extra);
      await ApiService.post('products', {
        'name': name.trim(),
        'sku': sku?.trim() ?? '',
        'barcode': ex['barcode'] ?? sku?.trim() ?? '',
        'category': category,
        if (_categoryIds[category] != null)
          'category_id':
              int.tryParse(_categoryIds[category]!) ?? _categoryIds[category],
        'unit': unit,
        'stock': stock,
        'price': sellPrice,
        'sell_price': sellPrice,
        'cost_price': buyPrice,
        'buy_price': buyPrice,
        'warranty': warranty,
        'min_stock': ?minAlertStock,
        if (imageAsset != null && imageAsset.startsWith('http'))
          'image_url': imageAsset,
        ...ex,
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
    Map<String, dynamic>? extra,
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
        'price': sellPrice < 0 ? 0 : sellPrice,
        'sell_price': sellPrice < 0 ? 0 : sellPrice,
        'cost_price': buyPrice < 0 ? 0 : buyPrice,
        'buy_price': buyPrice < 0 ? 0 : buyPrice,
        if (stock != null) 'stock': stock < 0 ? 0 : stock,
        ..._productExtra(extra),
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

  // ---- Accounts CRUD ----
  static Future<bool> addAccount({
    required String name,
    required String type,
    String? provider,
    String? accountNumber,
    double openingBalance = 0,
    DateTime? openingDate,
    bool hasCardOrMerchant = false,
  }) async {
    return _run(() async {
      await ApiService.post('accounts', {
        'name': name.trim(),
        'type': type,
        'account_type': type,
        if (provider != null && provider.isNotEmpty) 'provider': provider,
        if (accountNumber != null && accountNumber.isNotEmpty) ...{
          'account_number': accountNumber,
          'number': accountNumber,
        },
        'opening_balance': openingBalance,
        'balance': openingBalance,
        'opening_date': _dateStr(openingDate),
        'has_card_or_merchant': hasCardOrMerchant ? 1 : 0,
      });
      await refresh();
    });
  }

  static Future<bool> updateAccount(
    String id, {
    String? name,
    String? provider,
    String? accountNumber,
    double? balance,
  }) async {
    return _run(() async {
      await ApiService.post('accounts/update', {
        'id': int.tryParse(id) ?? id,
        if (name != null) 'name': name.trim(),
        'provider': ?provider,
        'account_number': ?accountNumber,
        'balance': ?balance,
      });
      await refresh();
    });
  }

  static Future<bool> deleteAccount(String id) async {
    return _run(() async {
      await ApiService.post('accounts/delete', {'id': int.tryParse(id) ?? id});
      await refresh();
    });
  }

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

  // ---- Parties CRUD + due payment (parties / parties/update /
  // parties/payment). Derived fallback parties have non-numeric ids;
  // those cannot be edited server-side and fail honestly. ----
  static bool _isServerPartyId(String id) => int.tryParse(id) != null;

  static Future<bool> addParty({
    required String type,
    required String name,
    required String phone,
    String? address,
    String? avatarPath,
    double openingDue = 0,
  }) async {
    return _run(() async {
      await ApiService.post('parties', {
        'type': type,
        'name': name.trim(),
        'phone': _cleanPhone(phone),
        'mobile': _cleanPhone(phone),
        if (address != null && address.isNotEmpty) 'address': address,
        'opening_due': openingDue.abs(),
        'due_balance': type == 'supplier'
            ? -openingDue.abs()
            : openingDue.abs(),
      });
      await refresh();
    });
  }

  static Future<bool> updateParty({
    required String partyId,
    required String name,
    required String phone,
    String? address,
    String? avatarPath,
    double? dueBalance,
  }) async {
    if (!_isServerPartyId(partyId)) {
      ApiService.showNotice(
        'এই পার্টি সার্ভারে নেই — আগে সদস্য লিস্ট থেকে যোগ করুন',
      );
      return false;
    }
    return _run(() async {
      await ApiService.post('parties/update', {
        'id': int.tryParse(partyId) ?? partyId,
        'name': name.trim(),
        'phone': _cleanPhone(phone),
        'mobile': _cleanPhone(phone),
        'address': ?address,
        'due_balance': ?dueBalance,
      });
      await refresh();
    });
  }

  /// New credit (due increase, no cash moves): parties/update with the
  /// new due_balance. Fails honestly for non-server parties.
  static Future<bool> recordPartyNewCredit({
    required String partyId,
    required double amount,
    required bool isSupplierCredit,
    String note = '',
    DateTime? timestamp,
  }) async {
    if (amount <= 0) return false;
    final idx = parties.indexWhere((p) => p.id == partyId);
    if (idx == -1 || !_isServerPartyId(partyId)) {
      ApiService.showNotice(
        'এই পার্টি সার্ভারে নেই — আগে সদস্য লিস্ট থেকে যোগ করুন',
      );
      return false;
    }
    return _run(() async {
      await ApiService.post('parties/credit', {
        'party_id': int.tryParse(partyId) ?? partyId,
        'id': int.tryParse(partyId) ?? partyId,
        'amount': amount,
        'note': note,
        'date': _dateStr(timestamp),
      });
      await refresh();
    });
  }

  /// Due collection/payment -> POST parties/payment (server reduces
  /// the due), then refresh so the list shows the reduced balance.
  /// Amount capped at outstanding due.
  static Future<bool> recordDuePayment({
    required String partyId,
    required double amount,
    bool isSupplierPayment = false,
    String accountType = 'cash',
    String? accountId,
    String note = '',
    DateTime? timestamp,
  }) async {
    if (amount <= 0) return false;
    final idx = parties.indexWhere((p) => p.id == partyId);
    final party = idx != -1 ? parties[idx] : null;
    final outstanding = party?.dueBalance.abs() ?? amount;
    final applied = Calc.applyDuePayment(dueAmount: outstanding, paid: amount);
    final payAmount = amount - applied.excess;
    if (payAmount <= 0) return false;
    return _run(() async {
      await ApiService.post('parties/payment', {
        'party_id': int.tryParse(partyId) ?? partyId,
        'id': int.tryParse(partyId) ?? partyId,
        if (party != null) 'party_name': party.name,
        if (party != null) 'party_type': party.type,
        if (party != null && party.phone.isNotEmpty) 'mobile': party.phone,
        'amount': payAmount,
        'type': isSupplierPayment ? 'supplier_payment' : 'collection',
        'account_type': accountType,
        'payment_method': accountType,
        if (accountId != null && accountId.isNotEmpty)
          'account_id': int.tryParse(accountId) ?? accountId,
        'note': note,
        'date': _dateStr(timestamp),
      });
      await refresh();
    });
  }

  /// Staff create -> POST staff.
  static Future<bool> addStaffMember({
    required String name,
    required String role,
    required String permissionsSummary,
    String? avatarPath,
    String? phone,
    String? address,
    double? salary,
    String? username,
    String? password,
  }) async {
    return _run(() async {
      await ApiService.post('staff', {
        'name': name.trim(),
        'role': role,
        'permissions': permissionsSummary,
        'permission': permissionsSummary,
        if (avatarPath != null && avatarPath.isNotEmpty) 'avatar': avatarPath,
        if (phone != null && phone.isNotEmpty) 'phone': _cleanPhone(phone),
        if (phone != null && phone.isNotEmpty) 'mobile': _cleanPhone(phone),
        if (address != null && address.isNotEmpty) 'address': address.trim(),
        'salary': ?salary,
        if (username != null && username.isNotEmpty)
          'username': username.trim(),
        if (password != null && password.isNotEmpty) 'password': password,
      });
      await refresh();
    });
  }

  /// Staff edit -> POST staff/update with id (never duplicates).
  static Future<bool> updateStaffMember({
    required String staffId,
    required String name,
    required String role,
    required String permissionsSummary,
    String? avatarPath,
    String? phone,
    String? address,
    double? salary,
    String? username,
    String? password,
  }) async {
    return _run(() async {
      await ApiService.post('staff/update', {
        'id': int.tryParse(staffId) ?? staffId,
        'name': name.trim(),
        'role': role,
        'permissions': permissionsSummary,
        'permission': permissionsSummary,
        if (avatarPath != null && avatarPath.isNotEmpty) 'avatar': avatarPath,
        if (phone != null && phone.isNotEmpty) 'phone': _cleanPhone(phone),
        if (phone != null && phone.isNotEmpty) 'mobile': _cleanPhone(phone),
        if (address != null && address.isNotEmpty) 'address': address.trim(),
        'salary': ?salary,
        if (username != null && username.isNotEmpty)
          'username': username.trim(),
        if (password != null && password.isNotEmpty) 'password': password,
      });
      await refresh();
    });
  }

  // Online order status advance: no status endpoint in contract.
  /// Advance an order one step via POST orders/status
  /// (pending -> confirmed -> delivered).
  static Future<bool> advanceOrderStatus(OnlineOrder order) async {
    final next = switch (order.status) {
      OrderStatus.pending => 'confirmed',
      OrderStatus.packing => 'delivered',
      OrderStatus.readyForPickup => 'delivered',
      _ => '',
    };
    if (next.isEmpty) return false;
    return _run(() async {
      await ApiService.post('orders/status', {
        'id':
            int.tryParse(order.orderId.replaceAll(RegExp(r'[^0-9]'), '')) ??
            order.orderId,
        'order_id':
            int.tryParse(order.orderId.replaceAll(RegExp(r'[^0-9]'), '')) ??
            order.orderId,
        'status': next,
      });
      await refresh();
    });
  }

  /// Directly set an online order status (e.g. confirmed, packing, on_the_way, delivered, cancelled).
  static Future<bool> setOrderStatus(
    OnlineOrder order,
    String apiStatus, {
    String reason = '',
  }) async {
    if (apiStatus.trim().isEmpty) return false;
    return _run(() async {
      final numericId =
          int.tryParse(order.orderId.replaceAll(RegExp(r'[^0-9]'), '')) ??
          order.orderId;
      await ApiService.post('orders/status', {
        'id': numericId,
        'order_id': numericId,
        'status': apiStatus.trim(),
        if (reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
      await refresh();
    });
  }

  /// Cancel an online order via orders/status endpoint.
  static Future<bool> cancelOrder(
    OnlineOrder order, {
    String reason = '',
  }) async {
    if (order.status == OrderStatus.completed ||
        order.status == OrderStatus.cancelled) {
      return false;
    }
    return _run(() async {
      final numericId =
          int.tryParse(order.orderId.replaceAll(RegExp(r'[^0-9]'), '')) ??
          order.orderId;
      await ApiService.post('orders/status', {
        'id': numericId,
        'order_id': numericId,
        'status': 'cancelled',
        if (reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
      await refresh();
    });
  }

  /// Fund transfer between own accounts: two real cashbook entries
  /// (out of source, into destination) tagged as transfer so income/
  /// expense reports exclude them.
  static Future<bool> transferFunds({
    required String fromAccId,
    required String toAccId,
    required double amount,
    String note = '',
    DateTime? timestamp,
  }) async {
    if (amount <= 0 || fromAccId == toAccId) return false;
    PaymentAccount? byId(String id) {
      final i = accounts.indexWhere((a) => a.id == id);
      return i == -1 ? null : accounts[i];
    }

    final from = byId(fromAccId);
    final to = byId(toAccId);
    if (from == null || to == null) {
      ApiService.showNotice('অ্যাকাউন্ট পাওয়া যায়নি');
      return false;
    }
    final oldFromBal = from.balance;
    final oldToBal = to.balance;
    final fromIsNumeric = int.tryParse(from.id) != null;
    final toIsNumeric = int.tryParse(to.id) != null;
    return _run(() async {
      await ApiService.post(
        'cashbook',
        _cashbookBody(
          isIncome: false,
          title: 'ট্রান্সফার: ${from.name} → ${to.name}',
          category: 'অ্যাকাউন্ট ট্রান্সফার',
          amount: amount,
          accountType: from.type,
          accountId: fromIsNumeric ? from.id : null,
          note: note,
          date: timestamp,
        ),
      );
      await ApiService.post(
        'cashbook',
        _cashbookBody(
          isIncome: true,
          title: 'ট্রান্সফার: ${from.name} → ${to.name}',
          category: 'অ্যাকাউন্ট ট্রান্সফার',
          amount: amount,
          accountType: to.type,
          accountId: toIsNumeric ? to.id : null,
          note: note,
          date: timestamp,
        ),
      );
      await refresh();

      // Ensure source & destination account balances reflect the transfer even if
      // the backend's POST cashbook endpoint does not mutate stored account.balance.
      final afterFrom = byId(from.id);
      final afterTo = byId(to.id);
      bool updatedServer = false;
      if (afterFrom != null && (afterFrom.balance - oldFromBal).abs() < 0.01) {
        final nextFromBal = (oldFromBal - amount).clamp(0.0, double.infinity);
        if (fromIsNumeric) {
          try {
            await ApiService.post('accounts/update', {
              'id': int.parse(from.id),
              'balance': nextFromBal,
            });
            updatedServer = true;
          } catch (_) {}
        }
        afterFrom.balance = nextFromBal;
      }
      if (afterTo != null && (afterTo.balance - oldToBal).abs() < 0.01) {
        final nextToBal = oldToBal + amount;
        if (toIsNumeric) {
          try {
            await ApiService.post('accounts/update', {
              'id': int.parse(to.id),
              'balance': nextToBal,
            });
            updatedServer = true;
          } catch (_) {}
        }
        afterTo.balance = nextToBal;
      }
      if (updatedServer) {
        await refresh();
      }
    });
  }

  /// Sale/purchase return -> POST returns. Server adjusts stock/due/
  /// cash per adjustment_mode; refresh after.
  static Future<bool> _recordReturn({
    required bool isPurchase,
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
    String? accountId,
    DateTime? timestamp,
  }) async {
    return _run(() async {
      await ApiService.post('returns', {
        'type': isPurchase ? 'purchase' : 'sale',
        'return_type': isPurchase ? 'purchase_return' : 'sale_return',
        'party_id': int.tryParse(partyId) ?? partyId,
        'party_name': partyName,
        'product_id': int.tryParse(productId) ?? productId,
        'qty': qty,
        'quantity': qty,
        'rate': rate,
        'price': rate,
        'amount': qty * rate,
        'is_exchange': isExchange ? 1 : 0,
        if (isExchange && exchangeProductId != null) ...{
          'exchange_product_id':
              int.tryParse(exchangeProductId) ?? exchangeProductId,
          'exchange_qty': exchangeQty,
          'exchange_rate': exchangeRate,
          'exchange_amount': exchangeQty * exchangeRate,
        },
        'reason': reason,
        'adjustment_mode': adjustmentMode,
        'payment_method': adjustmentMode,
        if (adjustmentMode != 'due') 'account_type': adjustmentMode,
        if (accountId != null && accountId.isNotEmpty)
          'account_id': int.tryParse(accountId) ?? accountId,
        'date': _dateStr(timestamp),
      });
      await refresh();
    });
  }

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
    String? accountId,
    DateTime? timestamp,
  }) => _recordReturn(
    isPurchase: false,
    partyId: partyId,
    partyName: partyName,
    productId: productId,
    qty: qty,
    rate: rate,
    isExchange: isExchange,
    exchangeProductId: exchangeProductId,
    exchangeQty: exchangeQty,
    exchangeRate: exchangeRate,
    reason: reason,
    adjustmentMode: adjustmentMode,
    accountId: accountId,
    timestamp: timestamp,
  );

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
    String? accountId,
    DateTime? timestamp,
  }) => _recordReturn(
    isPurchase: true,
    partyId: supplierId,
    partyName: supplierName,
    productId: productId,
    qty: qty,
    rate: rate,
    isExchange: isExchange,
    exchangeProductId: exchangeProductId,
    exchangeQty: exchangeQty,
    exchangeRate: exchangeRate,
    reason: reason,
    adjustmentMode: adjustmentMode,
    accountId: accountId,
    timestamp: timestamp,
  );
}
