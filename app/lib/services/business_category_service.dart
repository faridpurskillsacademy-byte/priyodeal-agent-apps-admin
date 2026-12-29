import 'dart:convert';

import 'api_service.dart';

/// Business category as returned by GET business-categories (public)
/// and embedded in agent/profile as `business_category`.
class BusinessCategory {
  const BusinessCategory({
    required this.id,
    this.nameBn = '',
    this.nameEn = '',
    this.slug = '',
    this.icon = '',
    this.features = const {},
  });

  final int id;
  final String nameBn;
  final String nameEn;
  final String slug;
  final String icon;

  /// Normalized feature keys enabled for this category.
  final Set<String> features;

  String name({required bool bn}) {
    final primary = bn ? nameBn : nameEn;
    if (primary.trim().isNotEmpty) return primary.trim();
    final fallback = bn ? nameEn : nameBn;
    return fallback.trim().isNotEmpty ? fallback.trim() : slug;
  }

  factory BusinessCategory.fromJson(Map<String, dynamic> json) {
    return BusinessCategory(
      id: parseCategoryId(json['id']) ?? 0,
      nameBn: apiStr(json, ['name_bn', 'nameBn', 'bn_name']),
      nameEn: apiStr(json, ['name_en', 'nameEn', 'en_name', 'name']),
      slug: apiStr(json, ['slug']),
      icon: apiStr(json, ['icon']),
      features: parseFeatures(json['features']),
    );
  }

  static int? parseCategoryId(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  /// Tolerant feature parsing: ["pos", ...], {"pos": true, ...},
  /// [{"key": "pos", "enabled": true}], "pos,inventory" or JSON string.
  static Set<String> parseFeatures(dynamic raw) {
    final out = <String>{};
    void add(dynamic value) {
      final key = normalizeFeature(value?.toString() ?? '');
      if (key.isNotEmpty) out.add(key);
    }

    if (raw is String) {
      final text = raw.trim();
      if (text.isEmpty) return out;
      try {
        return parseFeatures(jsonDecode(text));
      } catch (_) {
        for (final part in text.split(RegExp(r'[,|]'))) {
          add(part);
        }
        return out;
      }
    }
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final enabled =
              item['enabled'] ?? item['is_enabled'] ?? item['active'];
          if (enabled == false || enabled == 0 || enabled == '0') continue;
          add(item['key'] ?? item['slug'] ?? item['name'] ?? item['feature']);
        } else {
          add(item);
        }
      }
    } else if (raw is Map) {
      raw.forEach((key, value) {
        if (value == true || value == 1 || value == '1') add(key);
      });
    }
    return out;
  }

  static String normalizeFeature(String value) {
    var key = value.trim().toLowerCase().replaceAll(RegExp(r'[\s\-]+'), '_');
    key = key.replaceAll(RegExp(r'[^a-z0-9_]'), '');
    // Canonicalize common synonyms so tile gating matches server naming.
    const synonyms = {
      'pos_sale': 'pos',
      'point_of_sale': 'pos',
      'online_orders': 'orders',
      'online_order': 'orders',
      'dispatch_tracking': 'dispatch',
      'stock': 'inventory',
      'products': 'inventory',
      'product': 'inventory',
      'branch_transfer': 'transfer',
      'purchase_order': 'purchase',
      'purchases': 'purchase',
      'warranty': 'barcode',
      'dena_pawna': 'ledger',
      'parties': 'ledger',
      'due_ledger': 'ledger',
      'expenses': 'expense',
      'cash_closing': 'cash_close',
      'daily_closing': 'cash_close',
      'report': 'reports',
      'bank': 'accounts',
      'fund': 'accounts',
      'cash_book': 'cashbook',
      'staff_roles': 'staff',
      'employees': 'staff',
      'business_notes': 'notes',
      'payment_qr': 'qr',
      'offline_sync': 'sync',
    };
    return synonyms[key] ?? key;
  }
}

class BusinessCategoryService {
  /// Tile features the server actually lists per category (live data:
  /// every category carries pos/inventory/purchase/cashbook/staff/
  /// online_store/barcode/supplier/reports plus category extras like
  /// brand/shade/weight/expiry/size/color/batch). Only these gate
  /// All Modules tiles; core ERP tiles the server never lists
  /// (orders, ledger, expense, ...) always stay visible, and extras
  /// with no tile are stored on the account only.
  static const knownFeatureKeys = <String>{
    'pos',
    'inventory',
    'purchase',
    'cashbook',
    'staff',
    'barcode',
    'reports',
  };

  static List<BusinessCategory> cached = const [];

  /// GET business-categories (public, no auth). Accepts a bare list
  /// `[{...}]` or a wrapped `{data: [...]}` / `{business_categories: [...]}`.
  static Future<List<BusinessCategory>> fetch() async {
    final res = await ApiService.get('business-categories', auth: false);
    final categories = ApiService.listOf(res, const [
      'business_categories',
      'categories',
    ]).map(BusinessCategory.fromJson).where((c) => c.id > 0).toList();
    if (categories.isEmpty) {
      throw ApiException('No business categories available.');
    }
    cached = categories;
    return categories;
  }

  /// Minimal tile gating: hide a tile only when it is a server-listed
  /// feature tile, the category carries a feature list we understand,
  /// and this tile's feature is not in it. Empty / unknown-only lists
  /// and core tiles show everything (never lock the user out because
  /// the server used naming we do not know yet).
  static bool isTileVisible(Set<String> features, List<String> aliases) {
    final gateable = aliases
        .map(BusinessCategory.normalizeFeature)
        .where(knownFeatureKeys.contains)
        .toList();
    if (gateable.isEmpty || features.isEmpty) return true;
    if (features.intersection(knownFeatureKeys).isEmpty) return true;
    return gateable.any(features.contains);
  }
}
