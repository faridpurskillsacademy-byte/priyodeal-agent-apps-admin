import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Stateful in-memory fake of the live API contract, for tests only.
/// The app itself has no mock/local business data.
class ApiMock {
  ApiMock() {
    final today = DateTime.now().toIso8601String();
    products = [
      {
        'id': 1,
        'name': 'রূপচাঁদা সয়াবিন তেল (১ লিটার)',
        'sku': 'PD-1',
        'category': 'তেল ও ঘি',
        'unit': 'লিটার',
        'stock': 20,
        'cost_price': 172,
        'buy_price': 172,
        'price': 185,
        'sell_price': 185,
        'barcode': 'PD-1',
        'expiry_date': '2027-01-01',
        'batch_no': 'B1',
      },
      {
        'id': 2,
        'name': 'মিনিকেট প্রিমিয়াম চাল (২৫ কেজি)',
        'sku': 'PD-2',
        'category': 'চাল ও ডাল',
        'unit': 'বস্তা',
        'stock': 10,
        'cost_price': 1650,
        'buy_price': 1650,
        'price': 1800,
        'sell_price': 1800,
        'barcode': 'PD-2',
      },
    ];
    cashbook = [
      {
        'id': 1,
        'type': 'income',
        'title': 'আবুল কাশেম (নগদ বিক্রয়)',
        'amount': 1000,
        'category': 'পণ্য বিক্রয় (নগদ)',
        'account_type': 'cash',
        'payment_method': 'cash',
        'created_at': today,
      },
      {
        'id': 2,
        'type': 'income',
        'title': 'মেসার্স আল-আমিন ট্রেডার্স',
        'amount': 6500,
        'category': 'বাকি আদায়',
        'account_type': 'bank',
        'payment_method': 'bank',
        'created_at': today,
      },
      {
        'id': 3,
        'type': 'expense',
        'title': 'দোকান ভাড়া',
        'amount': 300,
        'category': 'দোকান ভাড়া',
        'account_type': 'cash',
        'payment_method': 'cash',
        'created_at': today,
      },
    ];
    orders = [
      {
        'id': 11,
        'invoice_no': 'INV-11',
        'customer_name': 'আবুল কাশেম',
        'customer_mobile': '01712345678',
        'items': [
          {
            'product_id': 1,
            'name': 'রূপচাঁদা সয়াবিন তেল (১ লিটার)',
            'price': 185,
            'cost': 172,
            'qty': 2,
          },
        ],
        'subtotal': 8000,
        'discount': 0,
        'total': 8000,
        'paid': 6000,
        'due': 2000,
        'payment_method': 'cash',
        'status': 'pending',
        'source': 'pos',
        'created_at': today,
      },
      {
        'id': 12,
        'invoice_no': 'INV-12',
        'customer_name': 'বাতিল ক্রেতা',
        'customer_mobile': '',
        'items': [
          {
            'product_id': 1,
            'name': 'তেল',
            'price': 185,
            'cost': 172,
            'qty': 10,
          },
        ],
        'subtotal': 99999,
        'discount': 0,
        'total': 99999,
        'paid': 0,
        'due': 99999,
        'payment_method': 'cash',
        'status': 'cancelled',
        'source': 'pos',
        'created_at': today,
      },
      {
        'id': 13,
        'invoice_no': 'ON-13',
        'customer_name': 'অনলাইন ক্রেতা',
        'customer_mobile': '01812345678',
        'items': [
          {
            'product_id': 2,
            'name': 'চাল',
            'price': 1800,
            'cost': 1650,
            'qty': 1,
          },
        ],
        'subtotal': 1800,
        'discount': 0,
        'total': 1800,
        'paid': 1800,
        'due': 0,
        'payment_method': 'mfs',
        'status': 'completed',
        'source': 'online',
        'created_at': today,
      },
    ];
    staff = [
      {
        'id': 1,
        'name': 'কামরুল হাসান',
        'role': 'Salesman',
        'permissions': 'POS',
      },
    ];
    purchases = [];
    categories = [
      {'id': 1, 'name': 'নিত্যপণ্য'},
      {'id': 2, 'name': 'তেল ও ঘি'},
      {'id': 3, 'name': 'চাল ও ডাল'},
      {'id': 4, 'name': 'দোকান ভাড়া', 'type': 'expense', 'is_active': 1},
      {'id': 5, 'name': 'কর্মচারী বেতন', 'type': 'expense', 'is_active': 1},
      {'id': 6, 'name': 'বাকি আদায়', 'type': 'income', 'is_active': 1},
    ];
    parties = [
      {
        'id': 1,
        'type': 'customer',
        'name': 'আবুল কাশেম',
        'phone': '01712345678',
        'due_balance': 2000,
      },
      {
        'id': 2,
        'type': 'supplier',
        'name': 'মেসার্স আল-আমিন ট্রেডার্স',
        'phone': '01912345678',
        'due_balance': -3000,
      },
    ];
    accounts = [
      {'id': 1, 'name': 'ক্যাশ (হাতে নগদ)', 'type': 'cash', 'balance': 700},
      {
        'id': 2,
        'name': 'ব্র্যাক ব্যাংক',
        'type': 'bank',
        'provider': 'ব্র্যাক ব্যাংক পিএলসি',
        'account_number': '123456',
        'balance': 6500,
      },
      {
        'id': 3,
        'name': 'বিকাশ মার্চেন্ট',
        'type': 'mfs',
        'provider': 'বিকাশ (bKash)',
        'account_number': '01712345678',
        'balance': 1200,
      },
    ];
    returns = [];
    invoiceSettings = {};
    settings = {
      'support_whatsapp': '01712345678',
      'support_email': 'support@priyodeal.example',
      'store_url': 'https://priyodeal.example/shop/test',
      'store_online': 1,
    };
  }

  late List<Map<String, dynamic>> products;
  late List<Map<String, dynamic>> cashbook;
  late List<Map<String, dynamic>> orders;
  late List<Map<String, dynamic>> staff;
  late List<Map<String, dynamic>> purchases;
  late List<Map<String, dynamic>> categories;
  late List<Map<String, dynamic>> parties;
  late List<Map<String, dynamic>> accounts;
  late List<Map<String, dynamic>> returns;
  late Map<String, dynamic> invoiceSettings;
  late Map<String, dynamic> settings;
  final Set<String> _idemKeys = {};
  Map<String, dynamic>? lastOrderBody;
  Map<String, dynamic>? lastCashbookBody;
  Map<String, dynamic>? lastPartyPaymentBody;
  Map<String, dynamic>? lastReturnBody;
  int _seq = 100;

  /// Business categories served by GET business-categories,
  /// mirroring the live wrapped shape and feature lists.
  List<Map<String, dynamic>> businessCategories = [
    {
      'id': 1,
      'name_bn': 'মুদি দোকান',
      'name_en': 'Grocery',
      'slug': 'grocery',
      'icon': '🛒',
      'features': [
        'pos',
        'inventory',
        'purchase',
        'cashbook',
        'staff',
        'online_store',
        'barcode',
        'supplier',
        'reports',
        'weight',
        'expiry',
      ],
    },
    {
      'id': 2,
      'name_bn': 'ফার্মেসি',
      'name_en': 'Pharmacy',
      'slug': 'pharmacy',
      'icon': '💊',
      'features': [
        'pos',
        'inventory',
        'purchase',
        'cashbook',
        'staff',
        'online_store',
        'barcode',
        'supplier',
        'reports',
        'expiry',
        'batch',
      ],
    },
    {
      'id': 3,
      'name_bn': 'গার্মেন্টস',
      'name_en': 'Garments',
      'slug': 'garments',
      'icon': '👕',
      'features': [
        'pos',
        'inventory',
        'purchase',
        'cashbook',
        'staff',
        'online_store',
        'barcode',
        'supplier',
        'reports',
        'size',
        'color',
      ],
    },
  ];

  /// Set >0 to fail that many business-categories requests (retry tests).
  int failBusinessCategoriesTimes = 0;
  Map<String, dynamic>? lastRegisterBody;
  Map<String, dynamic>? lastProfileUpdateBody;

  Map<String, dynamic> _categoryById(dynamic id) =>
      businessCategories.firstWhere(
        (c) => c['id'].toString() == id.toString(),
        orElse: () => businessCategories.first,
      );

  late Map<String, dynamic> agent = {
    'id': 1,
    'name': 'Test Partner',
    'mobile': '01712345678',
    'email': 'test@priyodeal.com',
    'shop_name': 'Test Shop',
    'address': 'Faridpur',
    'status': 'approved',
    'business_category_id': 1,
    'business_category': _categoryById(1),
  };

  http.Client get client => MockClient(_handle);

  /// Keep account balances in sync with cashbook movements, like the
  /// real backend (dashboard/accounts balances reflect entries).
  void _adjustAccount(dynamic accountId, String type, double delta) {
    var i = accounts.indexWhere(
      (a) => accountId != null && a['id'].toString() == accountId.toString(),
    );
    if (i == -1) {
      final sameType = accounts.where((a) => a['type'] == type).toList();
      if (sameType.length == 1) i = accounts.indexOf(sameType.first);
    }
    if (i != -1) {
      accounts[i]['balance'] =
          ((accounts[i]['balance'] as num?)?.toDouble() ?? 0) + delta;
    }
  }

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<http.Response> _handle(http.Request req) async {
    final route = req.url.queryParameters['route'] ?? '';
    final body = req.body.isEmpty
        ? <String, dynamic>{}
        : (jsonDecode(req.body) as Map).cast<String, dynamic>();
    switch (route) {
      case 'business-categories':
        if (failBusinessCategoriesTimes > 0) {
          failBusinessCategoriesTimes--;
          return _json({'message': 'Server error'}, 500);
        }
        // Public route: wrapped list, as the live API returns.
        return _json({'ok': true, 'business_categories': businessCategories});
      case 'register':
        lastRegisterBody = body;
        if (body['business_category_id'] == null ||
            !businessCategories.any(
              (c) => c['id'] == body['business_category_id'],
            )) {
          return _json({'message': 'Business category is required'}, 422);
        }
        if (body['email'] == 'test@priyodeal.com') {
          return _json({'message': 'Email already registered'}, 422);
        }
        return _json({
          'message': 'Registration received. Pending admin approval.',
          'status': 'pending',
        });
      case 'login':
        if (body['password'] != 'secret1') {
          return _json({'message': 'Wrong password'}, 401);
        }
        return _json({'token': 'test-token', 'agent': agent});
      case 'profile':
        return _json({'agent': agent});
      case 'profile/update':
        lastProfileUpdateBody = body;
        agent = {
          ...agent,
          'name': body['name'],
          'mobile': body['mobile'],
          'email': body['email'],
          'shop_name': body['shop_name'],
          'address': body['address'],
          if (body['business_category_id'] != null) ...{
            'business_category_id': body['business_category_id'],
            'business_category': _categoryById(body['business_category_id']),
          },
        };
        return _json({'message': 'Profile updated', 'agent': agent});
      case 'forgot/request':
        return _json({'message': 'If registered, OTP sent'});
      case 'forgot/verify':
        return body['otp'] == '123456'
            ? _json({'message': 'OTP verified'})
            : _json({'message': 'Invalid OTP'}, 422);
      case 'forgot/reset':
        return body['otp'] == '123456'
            ? _json({'message': 'Password reset done'})
            : _json({'message': 'Invalid OTP'}, 422);
      case 'logout':
        return _json({'message': 'Logged out'});
      case 'dashboard':
        return _json({
          'data': {
            'monthly_sales': 8000,
            'monthly_income': 7500,
            'monthly_expenses': 300,
            'cash_balance': 700,
            'bank_balance': 6500,
            'mfs_balance': 1200,
          },
        });
      case 'settings':
        return _json({'data': settings});
      case 'invoice-settings':
        if (req.method == 'POST') {
          invoiceSettings = {...invoiceSettings, ...body};
          return _json({'message': 'Saved', 'data': invoiceSettings});
        }
        return _json({'data': invoiceSettings});
      case 'parties':
        if (req.method == 'POST') {
          final party = {
            'id': ++_seq,
            'type': body['type'] ?? 'customer',
            'name': body['name'],
            'phone': body['phone'] ?? body['mobile'] ?? '',
            'address': body['address'] ?? '',
            'due_balance': body['due_balance'] ?? body['opening_due'] ?? 0,
          };
          parties.insert(0, party);
          return _json({'message': 'Party added', 'party': party});
        }
        return _json({'data': parties, 'total': parties.length});
      case 'parties/update':
        final pi = parties.indexWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        if (pi != -1) {
          parties[pi] = {
            ...parties[pi],
            if (body['name'] != null) 'name': body['name'],
            if (body['phone'] != null) 'phone': body['phone'],
            if (body['address'] != null) 'address': body['address'],
            if (body['due_balance'] != null) 'due_balance': body['due_balance'],
          };
        }
        return _json({'message': 'Party updated'});
      case 'parties/credit':
        final cpi = parties.indexWhere(
          (x) => x['id'].toString() == body['party_id'].toString(),
        );
        final camt = (body['amount'] as num?)?.toDouble() ?? 0;
        if (cpi != -1) {
          final due = (parties[cpi]['due_balance'] as num).toDouble();
          parties[cpi]['due_balance'] = due >= 0 ? due + camt : due - camt;
        }
        return _json({'message': 'Credit added'});
      case 'orders/status':
        final oi = orders.indexWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        if (oi != -1) orders[oi]['status'] = body['status'];
        return _json({'message': 'Order updated'});
      case 'parties/payment':
        lastPartyPaymentBody = body;
        final ppi = parties.indexWhere(
          (x) => x['id'].toString() == body['party_id'].toString(),
        );
        final amt = (body['amount'] as num?)?.toDouble() ?? 0;
        if (ppi != -1) {
          final due = (parties[ppi]['due_balance'] as num).toDouble();
          parties[ppi]['due_balance'] = due > 0 ? due - amt : due + amt;
          cashbook.insert(0, {
            'id': ++_seq,
            'type': due > 0 ? 'income' : 'expense',
            'title': '${parties[ppi]['name']} (আদায়)',
            'category': due > 0 ? 'বাকি আদায়' : 'সাপ্লায়ার পরিশোধ',
            'amount': amt,
            'account_type': body['account_type'] ?? 'cash',
            'payment_method': body['payment_method'] ?? 'cash',
            'date': body['date'],
            'created_at': DateTime.now().toIso8601String(),
          });
        }
        return _json({'message': 'Payment recorded'});
      case 'accounts':
        if (req.method == 'POST') {
          final acc = {
            'id': ++_seq,
            'name': body['name'],
            'type': body['type'],
            'provider': body['provider'] ?? '',
            'account_number': body['account_number'] ?? '',
            'balance': body['opening_balance'] ?? body['balance'] ?? 0,
          };
          accounts.add(acc);
          return _json({'message': 'Account added', 'account': acc});
        }
        return _json({'data': accounts, 'total': accounts.length});
      case 'accounts/update':
        final ai = accounts.indexWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        if (ai != -1) accounts[ai] = {...accounts[ai], ...body};
        return _json({'message': 'Account updated'});
      case 'accounts/delete':
        accounts.removeWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        return _json({'message': 'Account deleted'});
      case 'returns':
        if (req.method == 'POST') {
          lastReturnBody = body;
          returns.insert(0, {'id': ++_seq, ...body});
          return _json({'message': 'Return saved'});
        }
        return _json({'data': returns, 'total': returns.length});
      case 'categories/update':
        final ci = categories.indexWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        if (ci != -1) categories[ci] = {...categories[ci], ...body};
        return _json({'message': 'Category updated'});
      case 'categories/delete':
        categories.removeWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        return _json({'message': 'Category deleted'});
      case 'cashbook/update':
        final cbi = cashbook.indexWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        if (cbi != -1) cashbook[cbi] = {...cashbook[cbi], ...body};
        return _json({'message': 'Entry updated'});
      case 'cashbook/delete':
        cashbook.removeWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        return _json({'message': 'Entry deleted'});
      case 'staff/update':
        final si = staff.indexWhere(
          (x) => x['id'].toString() == body['id'].toString(),
        );
        if (si != -1) {
          staff[si] = {
            ...staff[si],
            'name': body['name'],
            'role': body['role'],
            'permissions': body['permissions'] ?? staff[si]['permissions'],
            if (body['phone'] != null) 'phone': body['phone'],
            if (body['salary'] != null) 'salary': body['salary'],
          };
        }
        return _json({'message': 'Staff updated'});
      case 'products':
        if (req.method == 'POST') {
          final p = {
            'id': ++_seq,
            'name': body['name'],
            'sku': body['sku'] ?? '',
            'category': body['category'] ?? 'নিত্যপণ্য',
            'unit': body['unit'] ?? 'পিস',
            'stock': body['stock'] ?? 0,
            'cost_price': body['cost_price'] ?? body['buy_price'] ?? 0,
            'buy_price': body['buy_price'] ?? body['cost_price'] ?? 0,
            'price': body['price'] ?? body['sell_price'] ?? 0,
            'sell_price': body['sell_price'] ?? body['price'] ?? 0,
            'barcode': body['barcode'] ?? body['sku'] ?? '',
            'expiry_date': body['expiry_date'] ?? '',
            'batch_no': body['batch_no'] ?? '',
            'size': body['size'] ?? '',
            'color': body['color'] ?? '',
            'brand': body['brand'] ?? '',
            'shade': body['shade'] ?? '',
            'weight': body['weight'] ?? '',
          };
          products.insert(0, p);
          return _json({'message': 'Product added', 'product': p});
        }
        return _json({'data': products, 'total': products.length});
      case 'products/update':
        final i = products.indexWhere(
          (p) => p['id'].toString() == body['id'].toString(),
        );
        if (i != -1) {
          products[i] = {
            ...products[i],
            if (body['name'] != null) 'name': body['name'],
            if (body['stock'] != null) 'stock': body['stock'],
            if (body['buy_price'] != null) 'buy_price': body['buy_price'],
            if (body['sell_price'] != null) 'sell_price': body['sell_price'],
          };
        }
        return _json({'message': 'Product updated'});
      case 'products/delete':
        products.removeWhere(
          (p) => p['id'].toString() == body['id'].toString(),
        );
        return _json({'message': 'Product deleted'});
      case 'categories':
        if (req.method == 'POST') {
          categories.add({
            'id': ++_seq,
            'name': body['name'],
            if (body['name_bn'] != null) 'name_bn': body['name_bn'],
            'status': 'active',
            'is_active': 1,
          });
          return _json({'message': 'Category added'});
        }
        return _json({'data': categories, 'total': categories.length});
      case 'orders':
        if (req.method == 'POST') {
          lastOrderBody = body;
          final idem = body['idempotency_key']?.toString() ?? '';
          if (idem.isNotEmpty && _idemKeys.contains(idem)) {
            return _json({
              'message': 'Duplicate ignored',
              'order': orders.first,
            });
          }
          if (idem.isNotEmpty) _idemKeys.add(idem);
          final items = (body['items'] as List? ?? []).cast<Map>();
          var subtotal = 0.0;
          for (final it in items) {
            final price =
                (it['price'] as num?)?.toDouble() ??
                (products.firstWhere(
                          (p) =>
                              p['id'].toString() == it['product_id'].toString(),
                          orElse: () => {'sell_price': 0},
                        )['sell_price']
                        as num)
                    .toDouble();
            subtotal += price * ((it['qty'] as num?)?.toDouble() ?? 1);
            final pi = products.indexWhere(
              (p) => p['id'].toString() == it['product_id'].toString(),
            );
            if (pi != -1) {
              products[pi]['stock'] =
                  (products[pi]['stock'] as num) - ((it['qty'] as num?) ?? 1);
            }
          }
          final total =
              subtotal -
              ((body['discount'] as num?)?.toDouble() ?? 0) +
              ((body['delivery_charge'] as num?)?.toDouble() ?? 0) +
              ((body['vat_amount'] as num?)?.toDouble() ??
                  (body['vat'] as num?)?.toDouble() ??
                  0);
          final paid = (body['paid'] as num?)?.toDouble() ?? 0;
          final order = {
            'id': ++_seq,
            'invoice_no': 'INV-$_seq',
            'customer_name': body['customer_name'],
            'customer_mobile': body['customer_mobile'],
            'items': items,
            'subtotal': subtotal,
            'discount': body['discount'] ?? 0,
            'total': total,
            'paid': paid,
            'due': total > paid ? total - paid : 0,
            'change': paid > total ? paid - total : 0,
            'payment_method': body['payment_method'] ?? 'cash',
            'delivery_charge': body['delivery_charge'] ?? 0,
            'vat_amount': body['vat_amount'] ?? body['vat'] ?? 0,
            'status': 'pending',
            'source': body['source'] ?? 'pos',
            'created_at': DateTime.now().toIso8601String(),
          };
          orders.insert(0, order);
          return _json({'message': 'Order placed', 'order': order});
        }
        return _json({'data': orders, 'total': orders.length});
      case 'cashbook':
        if (req.method == 'POST') {
          lastCashbookBody = body;
          _adjustAccount(
            body['account_id'],
            (body['account_type'] ?? body['payment_method'] ?? 'cash')
                .toString(),
            (body['type'] == 'income' || body['type'] == 'in' ? 1 : -1) *
                ((body['amount'] as num?)?.toDouble() ?? 0),
          );
          cashbook.insert(0, {
            'id': ++_seq,
            'type': body['type'],
            'title': body['title'],
            'category': body['category'],
            'amount': body['amount'],
            'account_type':
                body['account_type'] ?? body['payment_method'] ?? 'cash',
            'payment_method': body['payment_method'] ?? 'cash',
            'account_id': body['account_id'],
            'note': body['note'] ?? '',
            'date': body['date'],
            'created_at': body['date'] ?? DateTime.now().toIso8601String(),
          });
          return _json({'message': 'Entry saved'});
        }
        return _json({'data': cashbook, 'total': cashbook.length});
      case 'purchases':
        if (req.method == 'POST') {
          final items = (body['items'] as List? ?? []).cast<Map>();
          for (final it in items) {
            final name = (it['name'] ?? '').toString();
            final qty = (it['qty'] as num?)?.toDouble() ?? 0;
            final buy =
                (it['cost'] as num?)?.toDouble() ??
                (it['buy_price'] as num?)?.toDouble() ??
                0;
            var sell =
                (it['price'] as num?)?.toDouble() ??
                (it['sell_price'] as num?)?.toDouble() ??
                0;
            if (sell <= 0 && buy > 0) sell = (buy * 1.15).roundToDouble();
            final i = products.indexWhere((p) => p['name'] == name);
            if (i != -1) {
              products[i]['stock'] = (products[i]['stock'] as num) + qty;
            } else if (name.isNotEmpty) {
              products.insert(0, {
                'id': ++_seq,
                'name': name,
                'sku': 'PD-$_seq',
                'category': it['category'] ?? 'নিত্যপণ্য',
                'unit': it['unit'] ?? 'পিস',
                'stock': qty,
                'buy_price': buy,
                'sell_price': sell,
              });
            }
          }
          purchases.insert(0, {
            'id': ++_seq,
            'supplier_name': body['supplier_name'] ?? 'সাপ্লায়ার',
            'total': body['total'],
            'paid': body['paid'],
            'created_at': DateTime.now().toIso8601String(),
          });
          return _json({'message': 'Purchase saved'});
        }
        return _json({'data': purchases, 'total': purchases.length});
      case 'staff':
        if (req.method == 'POST') {
          if (body['id'] != null) {
            final i = staff.indexWhere(
              (s) => s['id'].toString() == body['id'].toString(),
            );
            if (i != -1) {
              staff[i] = {
                ...staff[i],
                'name': body['name'],
                'role': body['role'],
              };
            }
          } else {
            staff.add({
              'id': ++_seq,
              'name': body['name'],
              'role': body['role'],
              'permissions': body['permissions'] ?? '',
            });
          }
          return _json({'message': 'Staff saved'});
        }
        return _json({'data': staff, 'total': staff.length});
      default:
        return _json({'message': 'Unknown route $route'}, 404);
    }
  }
}
