import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

/// PriyoDeal policies (Privacy, Terms, Return/Refund, Delivery,
/// Merchant Agreement, Referral & Commission).
///
/// Content comes live from the admin (Super Admin -> Website Pages,
/// `pages` API route) so an admin edit shows in the app without an
/// update. The bundled copy in assets/policies.json is only the
/// offline / first-load fallback.
class PolicyPage {
  const PolicyPage({
    required this.slug,
    required this.titleEn,
    required this.titleBn,
    required this.body,
    this.updatedAt,
  });

  final String slug;
  final String titleEn;
  final String titleBn;
  final String body;
  final String? updatedAt;

  String title(bool bn) => bn ? titleBn : titleEn;

  PolicyPage copyWith({String? titleEn, String? body, String? updatedAt}) {
    return PolicyPage(
      slug: slug,
      titleEn: titleEn ?? this.titleEn,
      titleBn: titleBn,
      body: body ?? this.body,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

const List<String> _policyOrder = [
  'privacy',
  'terms',
  'return-refund',
  'delivery-policy',
  'merchant-agreement',
  'referral-policy',
];

IconData _policyIcon(String slug) {
  switch (slug) {
    case 'privacy':
      return Icons.privacy_tip_outlined;
    case 'terms':
      return Icons.description_outlined;
    case 'return-refund':
      return Icons.assignment_return_outlined;
    case 'delivery-policy':
      return Icons.local_shipping_outlined;
    case 'merchant-agreement':
      return Icons.handshake_outlined;
    case 'referral-policy':
      return Icons.link_rounded;
    default:
      return Icons.policy_outlined;
  }
}

Future<List<PolicyPage>> _loadBundledPolicies() async {
  final raw = await rootBundle.loadString('assets/policies.json');
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final rows = (decoded['policies'] as List).cast<Map<String, dynamic>>();
  return rows
      .map(
        (r) => PolicyPage(
          slug: r['slug'].toString(),
          titleEn: r['title'].toString(),
          titleBn: r['title_bn'].toString(),
          body: r['body'].toString(),
        ),
      )
      .toList();
}

/// Bundled copy first, then live admin content overrides by slug.
Future<List<PolicyPage>> loadPolicies() async {
  final bundled = await _loadBundledPolicies();
  final bySlug = {for (final p in bundled) p.slug: p};
  try {
    final res = await ApiService.get('pages', auth: false);
    for (final row in ApiService.listOf(res, const ['items'])) {
      final slug = (row['slug'] ?? '').toString();
      final body = (row['body'] ?? '').toString().trim();
      if (!_policyOrder.contains(slug) || body.isEmpty) continue;
      final base = bySlug[slug];
      if (base == null) continue;
      final title = (row['title'] ?? '').toString().trim();
      bySlug[slug] = base.copyWith(
        titleEn: title.isEmpty ? null : title,
        body: body,
        updatedAt: (row['updated_at'] ?? '').toString().trim().isEmpty
            ? null
            : row['updated_at'].toString().trim(),
      );
    }
  } catch (_) {
    // Offline / server unreachable: bundled copy stays.
  }
  return [
    for (final slug in _policyOrder)
      if (bySlug[slug] != null) bySlug[slug]!,
  ];
}

class PoliciesScreen extends StatefulWidget {
  const PoliciesScreen({super.key});

  @override
  State<PoliciesScreen> createState() => _PoliciesScreenState();
}

class _PoliciesScreenState extends State<PoliciesScreen> {
  late Future<List<PolicyPage>> _future;

  @override
  void initState() {
    super.initState();
    _future = loadPolicies();
  }

  @override
  Widget build(BuildContext context) {
    final bn = authLanguageNotifier.value == AppLanguage.bn;
    return Scaffold(
      appBar: AppBar(title: Text(bn ? 'নীতিমালা' : 'Policies')),
      body: FutureBuilder<List<PolicyPage>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final policies = snap.data ?? const <PolicyPage>[];
          if (policies.isEmpty) {
            return Center(
              child: Text(
                bn ? 'নীতিমালা লোড হয়নি' : 'Policies could not be loaded',
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < policies.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          _policyIcon(policies[i].slug),
                          color: PartnerTheme.primaryBlue,
                        ),
                        title: Text(
                          policies[i].title(bn),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          bn ? policies[i].titleEn : policies[i].titleBn,
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                PolicyDetailScreen(policy: policies[i]),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class PolicyDetailScreen extends StatelessWidget {
  const PolicyDetailScreen({super.key, required this.policy});

  final PolicyPage policy;

  @override
  Widget build(BuildContext context) {
    final bn = authLanguageNotifier.value == AppLanguage.bn;
    return Scaffold(
      appBar: AppBar(title: Text(policy.title(bn))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (policy.updatedAt != null) ...[
              Text(
                bn
                    ? 'সর্বশেষ হালনাগাদ: ${policy.updatedAt}'
                    : 'Last updated: ${policy.updatedAt}',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 12),
            ],
            SelectableText(
              policy.body,
              style: const TextStyle(fontSize: 13, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
