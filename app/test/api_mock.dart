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
        'buy_price': 172,
        'sell_price': 185,
      },
      {
        'id': 2,
        'name': 'মিনিকেট প্রিমিয়াম চাল (২৫ কেজি)',
        'sku': 'PD-2',
        'category': 'চাল ও ডাল',
        'unit': 'বস্তা',
        'stock': 10,
        'buy_price': 1650,
        'sell_price': 1800,
      },
    ];
    cashbook = [
      {
        'id': 1,
        'type': 'in',
        'title': 'আবুল কাশেম (নগদ বিক্রয়)',
        'amount': 1000,
        'payment_method': 'cash',
        'created_at': today,
      },
      {
        'id': 2,
        'type': 'in',
        'title': 'মেসার্স আল-আমিন ট্রেডার্স',
        'amount': 6500,
        'payment_method': 'bank',
        'created_at': today,
      },
      {
        'id': 3,
        'type': 'out',
        'title': 'দোকান ভাড়া',
        'amount': 300,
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
    ];
  }

  late List<Map<String, dynamic>> products;
  late List<Map<String, dynamic>> cashbook;
  late List<Map<String, dynamic>> orders;
  late List<Map<String, dynamic>> staff;
  late List<Map<String, dynamic>> purchases;
  late List<Map<String, dynamic>> categories;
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
        return _json({'data': <String, dynamic>{}});
      case 'products':
        if (req.method == 'POST') {
          final p = {
            'id': ++_seq,
            'name': body['name'],
            'sku': body['sku'] ?? '',
            'category': body['category'] ?? 'নিত্যপণ্য',
            'unit': body['unit'] ?? 'পিস',
            'stock': body['stock'] ?? 0,
            'buy_price': body['buy_price'] ?? 0,
            'sell_price': body['sell_price'] ?? 0,
          };
          products.insert(0, p);
          return _json({'message': 'Product added', 'product': p});
        }
        return _json({'data': products});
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
          categories.add({'id': ++_seq, 'name': body['name']});
          return _json({'message': 'Category added'});
        }
        return _json({'data': categories});
      case 'orders':
        if (req.method == 'POST') {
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
              ((body['delivery_charge'] as num?)?.toDouble() ?? 0);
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
            'status': 'pending',
            'created_at': DateTime.now().toIso8601String(),
          };
          orders.insert(0, order);
          return _json({'message': 'Order placed', 'order': order});
        }
        return _json({'data': orders});
      case 'cashbook':
        if (req.method == 'POST') {
          cashbook.insert(0, {
            'id': ++_seq,
            'type': body['type'],
            'title': body['title'],
            'category': body['category'],
            'amount': body['amount'],
            'payment_method': body['payment_method'] ?? 'cash',
            'note': body['note'] ?? '',
            'created_at': DateTime.now().toIso8601String(),
          });
          return _json({'message': 'Entry saved'});
        }
        return _json({'data': cashbook});
      case 'purchases':
        if (req.method == 'POST') {
          final items = (body['items'] as List? ?? []).cast<Map>();
          for (final it in items) {
            final name = (it['name'] ?? '').toString();
            final qty = (it['qty'] as num?)?.toDouble() ?? 0;
            final buy = (it['buy_price'] as num?)?.toDouble() ?? 0;
            var sell = (it['sell_price'] as num?)?.toDouble() ?? 0;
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
        return _json({'data': purchases});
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
        return _json({'data': staff});
      default:
        return _json({'message': 'Unknown route $route'}, 404);
    }
  }
}
