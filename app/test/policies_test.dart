import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bundled policies: 6 slugs, bodies present, merchant blank', () {
    final raw = File('assets/policies.json').readAsStringSync();
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final rows = (decoded['policies'] as List).cast<Map<String, dynamic>>();
    expect(rows.length, 6);
    expect(
      rows.map((r) => r['slug']).toList(),
      [
        'privacy',
        'terms',
        'return-refund',
        'delivery-policy',
        'merchant-agreement',
        'referral-policy',
      ],
    );
    for (final r in rows) {
      expect((r['body'] as String).length, greaterThan(1000), reason: '${r['slug']}');
      expect((r['title_bn'] as String).isNotEmpty, isTrue);
    }
    final merchant =
        rows.firstWhere((r) => r['slug'] == 'merchant-agreement')['body']
            as String;
    expect(merchant, contains('____'));
    for (final sample in [
      'Faridpur Travels',
      'Rajib',
      '26291473919002344',
      '02555333',
      '25225663366',
      '0173633366',
    ]) {
      expect(merchant, isNot(contains(sample)), reason: sample);
    }
  });
}
