// PriyoDeal Partner v2.0 Core Models (Merchant ERP + Marketplace Sync)

enum TransactionType { cashIn, dueOut, drawings }

class LedgerTransaction {
  final String id;
  final String customerName;
  final double amount;
  final TransactionType type;
  final String note;
  final String accountType; // 'cash', 'bank', 'mfs', 'ledger'
  final String branchName;
  final DateTime timestamp;
  final String? partyId;
  final String category;
  final String? accountId;

  LedgerTransaction({
    required this.id,
    required this.customerName,
    required this.amount,
    required this.type,
    required this.note,
    this.accountType = 'cash',
    this.branchName = 'ভাই ভাই স্টোর (মিরপুর)',
    required this.timestamp,
    this.partyId,
    this.category = '',
    this.accountId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerName': customerName,
    'amount': amount,
    'type': type.name,
    'note': note,
    'accountType': accountType,
    'branchName': branchName,
    'timestamp': timestamp.toIso8601String(),
    'partyId': partyId,
  };

  factory LedgerTransaction.fromJson(Map<String, dynamic> json) {
    final tStr = json['type']?.toString() ?? 'cashIn';
    TransactionType tType = TransactionType.cashIn;
    if (tStr == 'dueOut') tType = TransactionType.dueOut;
    if (tStr == 'drawings') tType = TransactionType.drawings;

    return LedgerTransaction(
      id: json['id'] ?? '',
      customerName: json['customerName'] ?? '',
      amount: (json['amount'] != null)
          ? double.tryParse(json['amount'].toString()) ?? 0
          : 0,
      type: tType,
      note: json['note'] ?? '',
      accountType: json['accountType'] ?? 'cash',
      branchName: json['branchName'] ?? 'ভাই ভাই স্টোর (মিরপুর)',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp']) ?? DateTime.now()
          : DateTime.now(),
      partyId: json['partyId'],
    );
  }
}

enum OrderStatus { pending, packing, readyForPickup, completed, cancelled }

class OnlineOrder {
  final String orderId;
  final String customerName;
  final String address;
  final String distance;
  final List<String> items;
  final double totalAmount;
  final double commissionRate;
  final bool isPrepaid;
  OrderStatus status;
  final String source; // 'online' | 'pos' | '' (unknown)
  final String rawStatus;
  final DateTime? date;
  final String customerPhone;

  OnlineOrder({
    required this.orderId,
    required this.customerName,
    required this.address,
    required this.distance,
    required this.items,
    required this.totalAmount,
    this.commissionRate = 0,
    required this.isPrepaid,
    this.status = OrderStatus.pending,
    this.source = '',
    this.rawStatus = '',
    this.date,
    this.customerPhone = '',
  });

  bool get isOnline => source == 'online';
  bool get isCancelled => status == OrderStatus.cancelled;

  double get commissionFee => totalAmount * commissionRate;
  double get merchantPayable => totalAmount - commissionFee;

  String get dispatchLabel {
    switch (status) {
      case OrderStatus.pending:
        return 'নিশ্চিত';
      case OrderStatus.packing:
        return 'প্যাকড';
      case OrderStatus.readyForPickup:
        return 'ডেলিভারির পথে';
      case OrderStatus.completed:
        return 'ডেলিভারড';
      case OrderStatus.cancelled:
        return 'বাতিল';
    }
  }
}

class BusinessProduct {
  final String id;
  String name;
  final String sku;
  String category;
  String unit;
  double stock; // Main branch stock
  double branch2Stock; // Uttara branch stock
  double buyPrice;
  double sellPrice;
  final String warranty;
  final bool isActive;
  final int minAlertStock;
  final String? imageAsset;
  final String expiryDate;
  final String batchNo;
  final String size;
  final String color;
  final String brand;
  final String shade;
  final String weight;
  final String barcode;
  final String imageUrl;
  final String categoryId;
  final String supplierId;
  final String supplierName;

  /// Per-size stock for garments, e.g. {'M': 10, 'L': 5, 'XL': 0}.
  /// Empty when the product has no size-wise stock.
  final Map<String, double> sizeStock;

  BusinessProduct({
    required this.id,
    required this.name,
    this.sku = 'SKU-101',
    this.category = 'নিত্যপণ্য',
    this.unit = 'পিস',
    required this.stock,
    this.branch2Stock = 5,
    required this.buyPrice,
    required this.sellPrice,
    this.warranty = 'প্রযোজ্য নয়',
    this.isActive = true,
    this.minAlertStock = 5,
    this.imageAsset,
    this.expiryDate = '',
    this.batchNo = '',
    this.size = '',
    this.color = '',
    this.brand = '',
    this.shade = '',
    this.weight = '',
    this.barcode = '',
    this.imageUrl = '',
    this.categoryId = '',
    this.supplierId = '',
    this.supplierName = '',
    this.sizeStock = const {},
  });

  bool get isLowStock => stock <= minAlertStock;

  /// True when any size carries stock — POS must ask for a size.
  bool get hasSizeStock => sizeStock.values.any((q) => q > 0);

  double get sizeStockTotal => sizeStock.values.fold(0.0, (sum, q) => sum + q);

  /// Sizes in canonical garments order (M, L, XL, XXL), then any
  /// other size keys the server sent, in their original order.
  List<String> get orderedSizes {
    const canonical = ['M', 'L', 'XL', 'XXL'];
    return [
      ...canonical.where(sizeStock.containsKey),
      ...sizeStock.keys.where((s) => !canonical.contains(s)),
    ];
  }

  /// Tolerant parse of the API `size_stock` map:
  /// {"M": 10, "L": "5"} -> {'M': 10.0, 'L': 5.0}. Anything else -> {}.
  static Map<String, double> parseSizeStock(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, double>{};
    raw.forEach((key, value) {
      final size = key.toString().trim();
      final qty = value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '');
      if (size.isNotEmpty && qty != null) out[size] = qty;
    });
    return out;
  }

  double get marginPercent {
    if (buyPrice <= 0) return 0;
    return ((sellPrice - buyPrice) / buyPrice) * 100;
  }

  factory BusinessProduct.fromJson(Map<String, dynamic> json) =>
      BusinessProduct(
        id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
        name: json['name'] ?? '',
        sku: json['sku'] ?? 'SKU-101',
        category: json['category'] ?? 'নিত্যপণ্য',
        unit: json['unit'] ?? 'পিস',
        stock: (json['stock'] != null)
            ? double.tryParse(json['stock'].toString()) ?? 0
            : 0,
        branch2Stock: (json['branch2Stock'] != null)
            ? double.tryParse(json['branch2Stock'].toString()) ?? 5
            : 5,
        buyPrice: (json['buyPrice'] != null)
            ? double.tryParse(json['buyPrice'].toString()) ?? 0
            : 0,
        sellPrice: (json['sellPrice'] != null)
            ? double.tryParse(json['sellPrice'].toString()) ?? 0
            : 0,
        warranty: json['warranty'] ?? 'প্রযোজ্য নয়',
        isActive: json['isActive'] ?? true,
        minAlertStock: json['minAlertStock'] ?? 5,
        imageAsset: json['imageAsset'],
        size: json['size']?.toString() ?? '',
        sizeStock: parseSizeStock(json['size_stock'] ?? json['sizeStock']),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sku': sku,
    'category': category,
    'unit': unit,
    'stock': stock,
    'branch2Stock': branch2Stock,
    'buyPrice': buyPrice,
    'sellPrice': sellPrice,
    'warranty': warranty,
    'isActive': isActive,
    'minAlertStock': minAlertStock,
    'imageAsset': imageAsset,
    'size': size,
    'size_stock': sizeStock,
  };
}

class BusinessParty {
  final String id;
  final String type; // 'customer' or 'supplier'
  final String name;
  final String phone;
  final String? address;
  final String? avatarPath;
  double
  dueBalance; // positive = customer owes shop, negative = shop owes supplier

  BusinessParty({
    required this.id,
    required this.type,
    required this.name,
    required this.phone,
    this.address,
    this.avatarPath,
    this.dueBalance = 0,
  });

  factory BusinessParty.fromJson(Map<String, dynamic> json) => BusinessParty(
    id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
    type: json['type'] ?? 'customer',
    name: json['name'] ?? '',
    phone: json['phone'] ?? '',
    address: json['address'],
    avatarPath: json['avatarPath'],
    dueBalance: (json['dueBalance'] != null)
        ? double.tryParse(json['dueBalance'].toString()) ?? 0
        : 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'name': name,
    'phone': phone,
    'address': address,
    'avatarPath': avatarPath,
    'dueBalance': dueBalance,
  };
}

class PaymentAccount {
  final String id;
  final String name;
  final String type; // 'cash', 'bank', 'mfs'
  final String? provider;
  final String? accountNumber;
  double balance;

  PaymentAccount({
    required this.id,
    required this.name,
    required this.type,
    this.provider,
    this.accountNumber,
    this.balance = 0,
  });

  factory PaymentAccount.fromJson(Map<String, dynamic> json) => PaymentAccount(
    id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
    name: json['name'] ?? 'Account',
    type: json['type'] ?? 'cash',
    provider: json['provider'],
    accountNumber: json['accountNumber'],
    balance: (json['balance'] != null)
        ? double.tryParse(json['balance'].toString()) ?? 0
        : 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type,
    'provider': provider,
    'accountNumber': accountNumber,
    'balance': balance,
  };
}

class BusinessSaleInvoice {
  final String invoiceNo;
  final String customerName;
  final String customerPhone;
  final List<Map<String, dynamic>> items;
  final double subtotal;
  final double discount;
  final double deliveryCharge;
  final double vatAmount;
  final double total;
  final double paidAmount;
  final double dueAmount;
  final String paymentMethod;
  final DateTime date;
  final String status;
  final String source;

  BusinessSaleInvoice({
    required this.invoiceNo,
    required this.customerName,
    required this.customerPhone,
    required this.items,
    required this.subtotal,
    this.discount = 0,
    this.deliveryCharge = 0,
    this.vatAmount = 0,
    required this.total,
    required this.paidAmount,
    required this.dueAmount,
    required this.paymentMethod,
    required this.date,
    this.status = '',
    this.source = '',
  });

  bool get isCancelled =>
      status.toLowerCase().contains('cancel') || status.contains('বাতিল');

  factory BusinessSaleInvoice.fromJson(Map<String, dynamic> json) =>
      BusinessSaleInvoice(
        invoiceNo: json['invoiceNo'] ?? '',
        customerName: json['customerName'] ?? '',
        customerPhone: json['customerPhone'] ?? '',
        items: List<Map<String, dynamic>>.from(json['items'] ?? []),
        subtotal: (json['subtotal'] != null)
            ? double.tryParse(json['subtotal'].toString()) ?? 0
            : 0,
        discount: (json['discount'] != null)
            ? double.tryParse(json['discount'].toString()) ?? 0
            : 0,
        deliveryCharge: (json['deliveryCharge'] != null)
            ? double.tryParse(json['deliveryCharge'].toString()) ?? 0
            : 0,
        vatAmount: (json['vatAmount'] != null)
            ? double.tryParse(json['vatAmount'].toString()) ?? 0
            : 0,
        total: (json['total'] != null)
            ? double.tryParse(json['total'].toString()) ?? 0
            : 0,
        paidAmount: (json['paidAmount'] != null)
            ? double.tryParse(json['paidAmount'].toString()) ?? 0
            : 0,
        dueAmount: (json['dueAmount'] != null)
            ? double.tryParse(json['dueAmount'].toString()) ?? 0
            : 0,
        paymentMethod: json['paymentMethod'] ?? 'ক্যাশ',
        date: json['date'] != null
            ? DateTime.tryParse(json['date']) ?? DateTime.now()
            : DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
    'invoiceNo': invoiceNo,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'items': items,
    'subtotal': subtotal,
    'discount': discount,
    'deliveryCharge': deliveryCharge,
    'vatAmount': vatAmount,
    'total': total,
    'paidAmount': paidAmount,
    'dueAmount': dueAmount,
    'paymentMethod': paymentMethod,
    'date': date.toIso8601String(),
  };
}

class BusinessNote {
  final String id;
  final String text;
  bool isDone;

  BusinessNote({required this.id, required this.text, this.isDone = false});

  factory BusinessNote.fromJson(Map<String, dynamic> json) => BusinessNote(
    id: json['id'] ?? '',
    text: json['text'] ?? '',
    isDone: json['isDone'] ?? false,
  );

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'isDone': isDone};
}

class ShopOutlet {
  final String id;
  final String name;
  final String location;
  double salesTotal;
  final int? categoryId;
  final String categoryName;
  final String phone;

  ShopOutlet({
    required this.id,
    required this.name,
    required this.location,
    required this.salesTotal,
    this.categoryId,
    this.categoryName = '',
    this.phone = '',
  });
}

class StaffMember {
  final String id;
  final String name;
  final String role;
  final String permissionsSummary;
  final String? avatarPath;
  final String phone;
  final double salary;

  StaffMember({
    required this.id,
    required this.name,
    required this.role,
    required this.permissionsSummary,
    this.avatarPath,
    this.phone = '',
    this.salary = 0,
  });
}

class QuotationRecord {
  final String id;
  final String clientName;
  final double amount;
  final String note;
  final DateTime date;

  QuotationRecord({
    required this.id,
    required this.clientName,
    required this.amount,
    required this.note,
    required this.date,
  });
}
