import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/business_category_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

class AllModulesScreen extends StatelessWidget {
  final VoidCallback onOpenPosSale;
  final VoidCallback onOpenPurchase;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenQuotation;
  final VoidCallback onOpenStock;
  final VoidCallback onOpenParties;
  final VoidCallback onOpenGroupTagada;
  final VoidCallback onOpenExpense;
  final VoidCallback onOpenCashClose;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenStaffRoles;
  final VoidCallback onOpenNotes;
  final VoidCallback onOpenQr;
  final VoidCallback onOpenCashBook;

  const AllModulesScreen({
    super.key,
    required this.onOpenPosSale,
    required this.onOpenPurchase,
    required this.onOpenOrders,
    required this.onOpenQuotation,
    required this.onOpenStock,
    required this.onOpenParties,
    required this.onOpenGroupTagada,
    required this.onOpenExpense,
    required this.onOpenCashClose,
    required this.onOpenReports,
    required this.onOpenAccounts,
    required this.onOpenStaffRoles,
    required this.onOpenNotes,
    required this.onOpenQr,
    required this.onOpenCashBook,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE8EAF6);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF052668), Color(0xFF0057FF)],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AuthService.isPersonalAccount
                            ? 'PriyoDeal'
                            : 'PriyoDeal Merchant ERP',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        AuthService.isPersonalAccount
                            ? 'ব্যক্তিগত হিসাব-নিকাশ'
                            : '${PartnerFinanceService.activeOutletName} • সব ১৮+ মডিউল',
                        style: const TextStyle(
                          color: Color(0xFFE0E7FF),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _section('বিক্রয় ও অনলাইন অর্ডার', mutedCol, cardBg, borderCol, [
            _ModItem(
              Icons.point_of_sale_rounded,
              'নতুন বিক্রি (POS)',
              PartnerTheme.primaryIndigo,
              onOpenPosSale,
              feature: 'pos',
            ),
            _ModItem(
              Icons.delivery_dining_rounded,
              'অনলাইন অর্ডার',
              PartnerTheme.primaryEmerald,
              onOpenOrders,
              feature: 'orders',
            ),
            _ModItem(
              Icons.local_shipping_rounded,
              'ডিসপ্যাচ ট্র্যাক',
              const Color(0xFF0284C7),
              onOpenOrders,
              feature: 'dispatch',
            ),
            _ModItem(
              Icons.description_rounded,
              'কোটেশন',
              const Color(0xFF7C3AED),
              onOpenQuotation,
              feature: 'quotation',
            ),
          ]),

          _section('পণ্য, স্টক ও গুদাম', mutedCol, cardBg, borderCol, [
            _ModItem(
              Icons.inventory_2_rounded,
              'পণ্য ও স্টক',
              PartnerTheme.accentTeal,
              onOpenStock,
              feature: 'inventory',
            ),
            _ModItem(
              Icons.swap_horiz_rounded,
              'শাখা ট্রান্সফার',
              const Color(0xFF2563EB),
              onOpenStock,
              feature: 'transfer',
            ),
            _ModItem(
              Icons.shopping_bag_rounded,
              'নতুন ক্রয় (PO)',
              PartnerTheme.warningAmber,
              onOpenPurchase,
              feature: 'purchase',
            ),
            _ModItem(
              Icons.qr_code_scanner_rounded,
              'বারকোড / ওয়ারেন্টি',
              const Color(0xFF0F766E),
              onOpenStock,
              feature: 'barcode',
            ),
          ]),

          _section('হিসাব, পার্টি ও ক্যাশ', mutedCol, cardBg, borderCol, [
            _ModItem(
              Icons.groups_rounded,
              'বাকি খাতা',
              PartnerTheme.dangerRose,
              onOpenParties,
              feature: 'ledger',
            ),
            _ModItem(
              Icons.campaign_rounded,
              'গ্রুপ তাগাদা',
              const Color(0xFFBE123C),
              onOpenGroupTagada,
              feature: 'group_tagada',
            ),
            _ModItem(
              Icons.payments_rounded,
              'খরচ ও উত্তোলন',
              const Color(0xFFDC2626),
              onOpenExpense,
              feature: 'expense',
            ),
            _ModItem(
              Icons.calculate_rounded,
              'ক্যাশ মিলাই',
              PartnerTheme.primaryEmerald,
              onOpenCashClose,
              feature: 'cash_close',
            ),
          ]),

          _section(
            'আর্থিক রিপোর্ট, টিম ও প্রতিষ্ঠান',
            mutedCol,
            cardBg,
            borderCol,
            [
              _ModItem(
                Icons.bar_chart_rounded,
                'লাভ-লোকসান ও ভ্যাট',
                PartnerTheme.primaryIndigo,
                onOpenReports,
                feature: 'reports',
              ),
              _ModItem(
                Icons.account_balance_rounded,
                'ব্যাংক ও ফান্ড',
                const Color(0xFF0284C7),
                onOpenAccounts,
                feature: 'accounts',
              ),
              _ModItem(
                Icons.menu_book_rounded,
                'দৈনিক ক্যাশ বই',
                PartnerTheme.accentTeal,
                onOpenCashBook,
                feature: 'cashbook',
              ),
              _ModItem(
                Icons.manage_accounts_rounded,
                'কর্মচারী ও রোল',
                const Color(0xFF475569),
                onOpenStaffRoles,
                feature: 'staff',
              ),
            ],
          ),

          _section('অতিরিক্ত সুবিধা', mutedCol, cardBg, borderCol, [
            _ModItem(
              Icons.checklist_rounded,
              'ব্যবসার নোট',
              PartnerTheme.warningAmber,
              onOpenNotes,
              feature: 'notes',
            ),
            _ModItem(
              Icons.qr_code_2_rounded,
              'পেমেন্ট QR',
              PartnerTheme.primaryIndigo,
              onOpenQr,
              feature: 'qr',
            ),
            _ModItem(
              Icons.verified_user_rounded,
              'প্রিয়ডিল সেটেলমেন্ট',
              PartnerTheme.primaryEmerald,
              onOpenOrders,
              feature: 'settlement',
            ),
            _ModItem(
              Icons.cloud_done_rounded,
              'অফলাইন সিঙ্ক',
              const Color(0xFF16A34A),
              () async {
                await PartnerFinanceService.refresh();
                ApiService.showNotice(
                  PartnerFinanceService.lastError ??
                      'সার্ভার থেকে ডাটা রিফ্রেশ হয়েছে',
                );
              },
              feature: 'sync',
            ),
          ]),
        ],
      ),
    );
  }

  /// Personal account: only personal-accounting modules. Business:
  /// existing business-category feature gating, unchanged.
  static const _personalFeatures = <String>{
    'ledger',
    'expense',
    'cash_close',
    'reports',
    'accounts',
    'cashbook',
    'sync',
  };

  bool _isVisible(_ModItem m) {
    if (AuthService.isPersonalAccount) {
      return _personalFeatures.contains(m.feature);
    }
    final features = AuthService.cachedAccount?.features ?? const <String>{};
    return BusinessCategoryService.isTileVisible(features, [
      if (m.feature != null) m.feature!,
    ]);
  }

  Widget _section(
    String title,
    Color muted,
    Color bg,
    Color border,
    List<_ModItem> items,
  ) {
    final visible = items.where(_isVisible).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(title, muted),
        _moduleGrid(bg, border, visible),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _sectionHeader(String title, Color col) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: col),
      ),
    );
  }

  Widget _moduleGrid(Color bg, Color border, List<_ModItem> allItems) {
    final items = allItems.where(_isVisible).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 4,
        childAspectRatio: 0.9,
        children: items.map((m) {
          return InkWell(
            onTap: m.onTap,
            borderRadius: BorderRadius.circular(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: m.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(m.icon, size: 22, color: m.color),
                ),
                const SizedBox(height: 5),
                Text(
                  m.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ModItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? feature;
  _ModItem(this.icon, this.label, this.color, this.onTap, {this.feature});
}
