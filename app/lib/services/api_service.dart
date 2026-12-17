import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Live API client for https://priyodeal.smrabby.com/api/
/// Route style: ?route=login (path /api/login kept as server fallback).
/// Only the bearer token (+ language, in AuthService) is persisted;
/// business data is never stored locally.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  bool get isUnauthorized => statusCode == 401 || statusCode == 403;
  @override
  String toString() => message;
}

/// Thrown/shown for modules that have no API endpoint yet.
class ApiPendingException extends ApiException {
  ApiPendingException()
    : super(
        'এই ফিচারের API এখনো আসেনি — শীঘ্রই আসছে (Coming soon / API pending)',
      );
}

class ApiService {
  static const String baseUrl = 'https://priyodeal.smrabby.com/api/';
  static const String _tokenKey = 'priyodeal_api_token_v1';

  /// Injectable for tests (MockClient). Null = real HTTP.
  static http.Client? debugClient;
  static String? _tokenCache;

  /// Global messenger so logic-layer pending/error notices reach the UI
  /// without changing any screen design. Wired in main.dart.
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static void showNotice(String message) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static Future<String?> token() async {
    if (_tokenCache != null) return _tokenCache;
    final prefs = await SharedPreferences.getInstance();
    // Drop legacy local-mock auth/business keys from older builds.
    for (final k in const [
      'priyodeal_accounts_v1',
      'priyodeal_session_email_v1',
      'partner_transactions_v2',
      'partner_products_v2',
      'partner_parties_v2',
      'partner_accounts_v2',
      'partner_invoices_v2',
      'partner_notes_v2',
      'partner_categories_v1',
      'seeded_multi_account_tx_v1',
      'seeded_party_tx_v1',
    ]) {
      if (prefs.containsKey(k)) await prefs.remove(k);
    }
    _tokenCache = prefs.getString(_tokenKey);
    return _tokenCache;
  }

  static Future<void> setToken(String? value) async {
    _tokenCache = value;
    final prefs = await SharedPreferences.getInstance();
    if (value == null || value.isEmpty) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, value);
    }
  }

  static Uri _uri(String route, [Map<String, String>? query]) =>
      Uri.parse(baseUrl).replace(queryParameters: {'route': route, ...?query});

  /// GET/POST a route. Returns decoded JSON (Map/List) or throws
  /// [ApiException] with the server message when available.
  static Future<dynamic> request(
    String route, {
    bool post = false,
    Map<String, dynamic>? body,
    bool auth = true,
    Map<String, String>? query,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (auth) {
      final t = await token();
      if (t != null && t.isNotEmpty) headers['Authorization'] = 'Bearer $t';
    }
    final client = debugClient ?? http.Client();
    final closeAfter = debugClient == null;
    try {
      final response =
          await (post
                  ? client.post(
                      _uri(route, query),
                      headers: headers,
                      body: jsonEncode(body ?? {}),
                    )
                  : client.get(_uri(route, query), headers: headers))
              .timeout(const Duration(seconds: 25));
      dynamic decoded;
      try {
        decoded = response.body.isEmpty ? null : jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map && decoded['success'] == false) {
          throw ApiException(
            _message(decoded) ?? 'Request failed',
            statusCode: response.statusCode,
          );
        }
        return decoded;
      }
      final msg = decoded is Map ? _message(decoded) : null;
      throw ApiException(
        msg ??
            (response.statusCode == 401
                ? 'Session expired. Please log in again.'
                : 'Server error (${response.statusCode}). Try again.'),
        statusCode: response.statusCode,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('Network timeout. Check internet and try again.');
    } catch (_) {
      throw ApiException('No internet / server unreachable. Try again.');
    } finally {
      if (closeAfter) client.close();
    }
  }

  static String? _message(Map<dynamic, dynamic> m) {
    for (final k in const ['message', 'error', 'msg']) {
      final v = m[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      if (v is Map) {
        // Laravel-style errors: {field: [msg]}
        for (final e in v.values) {
          if (e is List && e.isNotEmpty) return e.first.toString();
          if (e is String && e.isNotEmpty) return e;
        }
      }
    }
    final errors = m['errors'];
    if (errors is Map) {
      for (final e in errors.values) {
        if (e is List && e.isNotEmpty) return e.first.toString();
      }
    }
    return null;
  }

  static String? messageOf(dynamic decoded) =>
      decoded is Map ? _message(decoded) : null;

  /// Tolerant list extraction: [], {data:[]}, {products:[]}, {data:{items:[]}}
  static List<Map<String, dynamic>> listOf(
    dynamic decoded, [
    List<String> keys = const [],
  ]) {
    List<dynamic>? raw;
    if (decoded is List) raw = decoded;
    if (decoded is Map) {
      for (final k in [...keys, 'data', 'items', 'results', 'list']) {
        final v = decoded[k];
        if (v is List) {
          raw = v;
          break;
        }
        if (v is Map) {
          final inner = listOf(v, keys);
          if (inner.isNotEmpty) return inner;
        }
      }
    }
    if (raw == null) return const [];
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  /// Tolerant object extraction: {}, {data:{}}, {agent:{}}, {order:{}}
  static Map<String, dynamic> mapOf(
    dynamic decoded, [
    List<String> keys = const [],
  ]) {
    if (decoded is Map) {
      final m = decoded.map((k, v) => MapEntry(k.toString(), v));
      for (final k in [...keys, 'data']) {
        final v = m[k];
        if (v is Map) return v.map((a, b) => MapEntry(a.toString(), b));
      }
      return m;
    }
    return const {};
  }

  // ---- Typed endpoint helpers (contract) ----
  static Future<dynamic> get(
    String route, {
    bool auth = true,
    Map<String, String>? query,
  }) => request(route, auth: auth, query: query);

  /// Pagination total when the API provides one ({total: N} / meta).
  static int? totalOf(dynamic decoded) {
    if (decoded is Map) {
      for (final k in const ['total', 'total_count', 'count']) {
        final v = decoded[k];
        if (v is num) return v.toInt();
        if (v is String) {
          final n = int.tryParse(v);
          if (n != null) return n;
        }
      }
      final meta = decoded['meta'];
      if (meta is Map) return totalOf(meta);
      final data = decoded['data'];
      if (data is Map) return totalOf(data);
    }
    return null;
  }

  static Future<dynamic> post(
    String route,
    Map<String, dynamic> body, {
    bool auth = true,
  }) => request(route, post: true, body: body, auth: auth);
}

/// Field readers tolerant of snake_case / camelCase / string numbers.
double apiNum(Map<String, dynamic> m, List<String> keys, [double fb = 0]) {
  for (final k in keys) {
    final v = m[k];
    if (v is num) return v.toDouble();
    if (v is String) {
      final p = double.tryParse(v.replaceAll(',', ''));
      if (p != null) return p;
    }
  }
  return fb;
}

String apiStr(Map<String, dynamic> m, List<String> keys, [String fb = '']) {
  for (final k in keys) {
    final v = m[k];
    if (v != null && v.toString().trim().isNotEmpty) return v.toString().trim();
  }
  return fb;
}

DateTime apiDate(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final v = m[k];
    if (v is String) {
      final d = DateTime.tryParse(v.replaceFirst(' ', 'T'));
      if (d != null) return d;
    }
  }
  return DateTime.now();
}
