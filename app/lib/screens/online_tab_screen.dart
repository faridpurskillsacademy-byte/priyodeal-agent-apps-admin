import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'invoice_voucher_screen.dart';
import 'online_store_modules.dart';
import 'return_screen.dart';

/// Complete standalone Online Store & Marketplace Seller Dashboard inside the
/// bottom-nav "অনলাইন" tab. Contains ONLY online/app-related management tools,
/// KPI analytics, order pipeline, storefront toggle, and live order dispatch.
class OnlineTabScreen extends StatefulWidget {
  final VoidCallback onOrdersUpdated;

  const OnlineTabScreen({super.key, required this.onOrdersUpdated});

  @override
  State<OnlineTabScreen> createState() => _OnlineTabScreenState();
}

class _OnlineTabScreenState extends State<OnlineTabScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'সব';
  bool? _storeOnline; // from GET settings; null = API has not said
  Map<String, Map<String, dynamic>> _customerReviews = {};

  static const String _reviewsStorageKey = 'online_customer_reviews_v1';

  @override
  void initState() {
    super.initState();
    _loadStorePrefs();
    _loadCustomerReviews();
  }

  Future<void> _loadCustomerReviews() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_reviewsStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final loaded = <String, Map<String, dynamic>>{};
        decoded.forEach((k, v) {
          if (v is Map) loaded[k] = Map<String, dynamic>.from(v);
        });
        if (mounted) setState(() => _customerReviews = loaded);
      }
    } catch (_) {}
  }

  Future<void> _saveCustomerReview(
    OnlineOrder order,
    int rating,
    String comment,
  ) async {
    final next = Map<String, Map<String, dynamic>>.from(_customerReviews);
    next[order.orderId] = {
      'rating': rating,
      'comment': comment.trim(),
      'customerName': order.customerName,
      'customerPhone': order.customerPhone,
      'updatedAt': DateTime.now().toIso8601String(),
    };
    setState(() => _customerReviews = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_reviewsStorageKey, jsonEncode(next));
    } catch (_) {}
  }

  Future<void> _openCustomerReviewDialog(OnlineOrder order) async {
    final existing = _customerReviews[order.orderId];
    int rating = (existing?['rating'] as num?)?.toInt() ?? 5;
    final commentCtrl = TextEditingController(
      text: (existing?['comment'] ?? '').toString(),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'কাস্টমারকে রিভিউ দিন',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                '${order.customerName} (#${order.orderId})',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (idx) {
                  final star = idx + 1;
                  return IconButton(
                    onPressed: () => setDState(() => rating = star),
                    icon: Icon(
                      star <= rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 32,
                    ),
                  );
                }),
              ),
              Text(
                'রেটিং: ${PartnerFinanceService.toBn(rating)} / ৫',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'কাস্টমার সম্পর্কে মন্তব্য (ঐচ্ছিক)',
                  hintText: 'যেমন: সময়মতো পেমেন্ট ও ডেলিভারি গ্রহণ করেছে...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('রিভিউ সংরক্ষণ'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await _saveCustomerReview(order, rating, commentCtrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${order.customerName}-এর জন্য রিভিউ সংরক্ষিত হয়েছে!'),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
    }
    commentCtrl.dispose();
  }

  Future<void> _confirmCancelOrder(OnlineOrder order) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'অর্ডার বাতিল করবেন?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${order.customerName} (#${order.orderId}) — ${PartnerFinanceService.formatTaka(order.totalAmount)}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(
                labelText: 'বাতিলের কারণ (ঐচ্ছিক)',
                hintText: 'যেমন: স্টক নেই / ক্রেতা বাতিল করেছে',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('না'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: PartnerTheme.dangerRose,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('হ্যাঁ, বাতিল করুন'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final ok = await PartnerFinanceService.cancelOrder(
        order,
        reason: reasonCtrl.text,
      );
      if (ok && mounted) {
        setState(() {});
        widget.onOrdersUpdated();
      }
    }
    reasonCtrl.dispose();
  }

  Future<void> _loadStorePrefs() async {
    if (mounted) {
      setState(() => _storeOnline = PartnerFinanceService.storeOnline);
    }
  }

  Future<void> _toggleStoreStatus(bool v) async {
    // No store open/close endpoint in the API contract — do not fake
    // the toggle; it stays at the server-reported state.
    ApiService.showNotice('অনলাইন শপ চালু/বন্ধের API এখনো আসেনি (API pending)');
  }

  Future<void> _addManualOnlineOrder() async {
    final custCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final itemCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    bool isPrepaid = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'নতুন অনলাইন অর্ডার যোগ করুন',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: custCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'ক্রেতার নাম *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ডেলিভারি ঠিকানা',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: itemCtrl,
                  decoration: const InputDecoration(
                    labelText: 'পণ্যের বিবরণ * (যেমন: চাল ৫ কেজি)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'মোট অর্ডার মূল্য (৳) *',
                    prefixText: '৳ ',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'অগ্রিম পেমেন্ট (Prepaid)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  value: isPrepaid,
                  onChanged: (v) => setDState(() => isPrepaid = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল'),
            ),
            ElevatedButton(
              onPressed: () {
                if (custCtrl.text.trim().isEmpty ||
                    (double.tryParse(amtCtrl.text.trim()) ?? 0) <= 0) {
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('অর্ডার যুক্ত করুন'),
            ),
          ],
        ),
      ),
    );

    if (created == true && mounted) {
      // Manual amount-only order has no API shape (orders need product
      // items) — do not fake-save locally.
      ApiService.showNotice(ApiPendingException().message);
    }
  }

  void _openOrderVoucher(OnlineOrder order) {
    // Real invoice (with real items) from the orders API.
    final match = PartnerFinanceService.invoices
        .where((i) => i.invoiceNo == order.orderId)
        .firstOrNull;
    final inv =
        match ??
        BusinessSaleInvoice(
          invoiceNo: order.orderId,
          customerName: order.customerName,
          customerPhone: order.customerPhone,
          items: const [],
          subtotal: order.totalAmount,
          discount: 0,
          deliveryCharge: 0,
          total: order.totalAmount,
          paidAmount: order.isPrepaid ? order.totalAmount : 0,
          dueAmount: order.isPrepaid ? 0 : order.totalAmount,
          paymentMethod: order.isPrepaid
              ? 'অনলাইন প্রিপেইড'
              : 'ক্যাশ অন ডেলিভারি (COD)',
          date: order.date ?? DateTime.now(),
        );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            InvoiceVoucherScreen(invoice: inv, customerAddress: order.address),
      ),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final allOrders = PartnerFinanceService.onlineOrders;
    final pendingCnt = allOrders
        .where((o) => o.status == OrderStatus.pending)
        .length;
    final packingCnt = allOrders
        .where((o) => o.status == OrderStatus.packing)
        .length;
    final transitCnt = allOrders
        .where((o) => o.status == OrderStatus.readyForPickup)
        .length;
    final doneCnt = allOrders
        .where((o) => o.status == OrderStatus.completed)
        .length;
    final deliveryRate = allOrders.isEmpty
        ? 0
        : ((doneCnt / allOrders.length) * 100).round();
    final liveProducts = PartnerFinanceService.products
        .where((p) => p.isActive)
        .length;

    final q = _searchQuery.trim().toLowerCase();
    final filteredOrders = allOrders.where((o) {
      final statusOk = _statusFilter == 'সব' ||
          ((_statusFilter == 'অর্ডার' || _statusFilter == 'অ্যাকসেপ্ট') &&
              o.status == OrderStatus.pending) ||
          o.dispatchLabel == _statusFilter;
      if (!statusOk) return false;
      if (q.isEmpty) return true;
      return o.orderId.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.address.toLowerCase().contains(q) ||
          o.items.any((it) => it.toLowerCase().contains(q));
    }).toList();

    // Store link only from GET settings — never fabricated.
    final storeLink = PartnerFinanceService.storeUrl;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Standalone Online Storefront Status Bar ────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _storeOnline == true
                    ? PartnerTheme.primaryEmerald.withValues(alpha: 0.4)
                    : borderCol,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color:
                        (_storeOnline == true
                                ? PartnerTheme.primaryEmerald
                                : mutedCol)
                            .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.storefront_rounded,
                    size: 20,
                    color: _storeOnline == true
                        ? PartnerTheme.primaryEmerald
                        : mutedCol,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: _storeOnline == true
                                  ? PartnerTheme.primaryEmerald
                                  : mutedCol,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _storeOnline == null
                                ? 'অনলাইন শপের অবস্থা API থেকে আসেনি'
                                : (_storeOnline!
                                      ? 'অনলাইন শপ লাইভ'
                                      : 'অনলাইন শপ বন্ধ'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _storeOnline == true
                                  ? PartnerTheme.primaryEmerald
                                  : mutedCol,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      InkWell(
                        onTap: () {
                          if (storeLink.isEmpty) {
                            ApiService.showNotice(
                              'শপের লিংক API (settings) থেকে আসেনি',
                            );
                            return;
                          }
                          Clipboard.setData(ClipboardData(text: storeLink));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'অনলাইন শপের লিংক কপি হয়েছে — ফেসবুক বা হোয়াটসঅ্যাপে শেয়ার করুন!',
                              ),
                              backgroundColor: PartnerTheme.primaryBlue,
                            ),
                          );
                        },
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                storeLink.isEmpty
                                    ? 'শপের লিংক সেট করা নেই (settings API)'
                                    : storeLink,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: mutedCol,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.share_rounded,
                              size: 12,
                              color: PartnerTheme.primaryBlue,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _storeOnline ?? false,
                  activeThumbColor: PartnerTheme.primaryEmerald,
                  onChanged: _toggleStoreStatus,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── 2. Executive Online KPI & Settlement Hero Dashboard Card ──────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A2E6E), Color(0xFF0057FF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x280057FF),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'প্রিয়ডিল অনলাইন বিক্রয়',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2),
                      ],
                    ),
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const OnlinePayoutScreen(),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'পেআউট দেখুন',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      PartnerFinanceService.formatTaka(
                        PartnerFinanceService.priyodealSettlementGross,
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 24,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'কমিশন বাদে প্রাপ্য (API অনুযায়ী)',
                          style: TextStyle(color: Colors.white70, fontSize: 10),
                        ),
                        Text(
                          PartnerFinanceService.formatTaka(
                            PartnerFinanceService.priyodealSettlementNet,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF6EE7B7),
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      _heroMiniStat(
                        'মোট অর্ডার',
                        '${PartnerFinanceService.toBn(allOrders.length)}টি',
                      ),
                      Container(width: 1, height: 24, color: Colors.white24),
                      _heroMiniStat(
                        'ডেলিভারি রেট',
                        '${PartnerFinanceService.toBn(deliveryRate)}%',
                      ),
                      Container(width: 1, height: 24, color: Colors.white24),
                      _heroMiniStat(
                        'অনলাইন পণ্য',
                        '${PartnerFinanceService.toBn(liveProducts)}টি',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── 3. Interactive 4-Step Order Pipeline Strip ────────────────────
          Row(
            children: [
              _pipelineTile(
                'অর্ডার',
                pendingCnt,
                PartnerTheme.warningAmber,
                cardBg,
                borderCol,
              ),
              const SizedBox(width: 8),
              _pipelineTile(
                'প্যাকড',
                packingCnt,
                PartnerTheme.primaryBlue,
                cardBg,
                borderCol,
              ),
              const SizedBox(width: 8),
              _pipelineTile(
                'ডেলিভারির পথে',
                transitCnt,
                PartnerTheme.primaryIndigo,
                cardBg,
                borderCol,
              ),
              const SizedBox(width: 8),
              _pipelineTile(
                'ডেলিভারড',
                doneCnt,
                PartnerTheme.primaryEmerald,
                cardBg,
                borderCol,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── 4. Online Store Management App Modules (6 Working Tools) ──────
          const Text(
            'অনলাইন শপ ম্যানেজমেন্ট',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: [
              _onlineModuleTile(
                cardBg: cardBg,
                borderCol: borderCol,
                icon: Icons.shopping_bag_outlined,
                color: PartnerTheme.primaryBlue,
                label: 'অনলাইন পণ্য',
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const OnlineCatalogScreen(),
                    ),
                  );
                  await _loadStorePrefs();
                },
              ),
              _onlineModuleTile(
                cardBg: cardBg,
                borderCol: borderCol,
                icon: Icons.local_shipping_outlined,
                color: const Color(0xFF0284C7),
                label: 'কুরিয়ার ও ডেলিভারি',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const OnlineCourierScreen(),
                  ),
                ),
              ),
              _onlineModuleTile(
                cardBg: cardBg,
                borderCol: borderCol,
                icon: Icons.local_offer_outlined,
                color: PartnerTheme.primaryIndigo,
                label: 'অফার ও কুপন',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const OnlineCouponsScreen(),
                  ),
                ),
              ),
              _onlineModuleTile(
                cardBg: cardBg,
                borderCol: borderCol,
                icon: Icons.account_balance_wallet_outlined,
                color: PartnerTheme.primaryEmerald,
                label: 'পেআউট ও হিসাব',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OnlinePayoutScreen()),
                ),
              ),
              _onlineModuleTile(
                cardBg: cardBg,
                borderCol: borderCol,
                icon: Icons.star_outline_rounded,
                color: const Color(0xFFD97706),
                label: 'রিভিউ ও চ্যাট',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const OnlineReviewsScreen(),
                  ),
                ),
              ),
              _onlineModuleTile(
                cardBg: cardBg,
                borderCol: borderCol,
                icon: Icons.bar_chart_rounded,
                color: PartnerTheme.dangerRose,
                label: 'অনলাইন রিপোর্ট',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const OnlineAnalyticsScreen(),
                  ),
                ),
              ),
              _onlineModuleTile(
                cardBg: cardBg,
                borderCol: borderCol,
                icon: Icons.assignment_return_outlined,
                color: const Color(0xFFEA580C),
                label: 'পণ্য ফেরত',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ReturnScreen(isPurchaseReturn: false),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── 5. Live Online Orders & Dispatch Header + Add Order + Search ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'অনলাইন অর্ডার ও ডিসপ্যাচ (${PartnerFinanceService.toBn(filteredOrders.length)})',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton.icon(
                onPressed: _addManualOnlineOrder,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text(
                  'নতুন অর্ডার',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryBlue.withValues(
                    alpha: 0.1,
                  ),
                  foregroundColor: PartnerTheme.primaryBlue,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 32),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
            decoration: InputDecoration(
              hintText: 'অর্ডার আইডি, ক্রেতা বা ঠিকানা খুঁজুন...',
              hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 19,
                color: PartnerTheme.primaryBlue,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: cardBg,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: borderCol),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: borderCol),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Status Filter Chips (including Order/Accept & Cancel)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['সব', 'অর্ডার', 'প্যাকড', 'ডেলিভারির পথে', 'ডেলিভারড', 'বাতিল']
                  .map((label) {
                    final sel = label == _statusFilter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: sel ? Colors.white : null,
                          ),
                        ),
                        selected: sel,
                        selectedColor: PartnerTheme.primaryBlue,
                        onSelected: (_) =>
                            setState(() => _statusFilter = label),
                      ),
                    );
                  })
                  .toList(),
            ),
          ),
          const SizedBox(height: 10),

          if (filteredOrders.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 36,
                    color: mutedCol.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'কোনো অনলাইন অর্ডার নেই (POS অর্ডার এখানে দেখানো হয় না)',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: mutedCol,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          else
            ...filteredOrders.map(
              (order) => _buildOrderCard(order, cardBg, borderCol, mutedCol),
            ),
        ],
      ),
    );
  }

  Widget _heroMiniStat(String label, String val) {
    return Expanded(
      child: Column(
        children: [
          Text(
            val,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _pipelineTile(
    String label,
    int count,
    Color accent,
    Color cardBg,
    Color borderCol,
  ) {
    final active = _statusFilter == label;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _statusFilter = active ? 'সব' : label),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? accent : cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: active ? accent : borderCol),
          ),
          child: Column(
            children: [
              Text(
                PartnerFinanceService.toBn(count),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : accent,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label == 'ডেলিভারির পথে' ? 'পথে' : label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : null,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _onlineModuleTile({
    required Color cardBg,
    required Color borderCol,
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(
    OnlineOrder order,
    Color cardBg,
    Color borderCol,
    Color mutedCol,
  ) {
    final statusCol = order.status == OrderStatus.completed
        ? PartnerTheme.primaryEmerald
        : (order.status == OrderStatus.cancelled
              ? PartnerTheme.dangerRose
              : (order.status == OrderStatus.pending
                    ? PartnerTheme.warningAmber
                    : PartnerTheme.primaryBlue));
    final review = _customerReviews[order.orderId];
    final int? reviewRating = (review?['rating'] as num?)?.toInt();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${order.customerName} (#${order.orderId})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      (order.isPrepaid
                              ? PartnerTheme.primaryEmerald
                              : PartnerTheme.warningAmber)
                          .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  order.isPrepaid ? 'Prepaid' : 'COD',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: order.isPrepaid
                        ? PartnerTheme.primaryEmerald
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusCol.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  order.status == OrderStatus.pending ? 'অর্ডার' : order.dispatchLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: statusCol,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'স্ট্যাটাস পরিবর্তন করুন',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.more_vert_rounded, size: 19),
                onSelected: (v) async {
                  if (v == 'cancelled') {
                    await _confirmCancelOrder(order);
                    return;
                  }
                  final ok = await PartnerFinanceService.setOrderStatus(order, v);
                  if (ok && mounted) {
                    setState(() {});
                    widget.onOrdersUpdated();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'confirmed',
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline, size: 17, color: PartnerTheme.primaryBlue),
                        SizedBox(width: 8),
                        Text('অ্যাকসেপ্ট', style: TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'packing',
                    child: Row(
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 17, color: PartnerTheme.primaryBlue),
                        SizedBox(width: 8),
                        Text('প্যাকড'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'ready_for_pickup',
                    child: Row(
                      children: [
                        Icon(Icons.local_shipping_outlined, size: 17, color: PartnerTheme.primaryIndigo),
                        SizedBox(width: 8),
                        Text('ডেলিভারির পথে'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delivered',
                    child: Row(
                      children: [
                        Icon(Icons.done_all_rounded, size: 17, color: PartnerTheme.primaryEmerald),
                        SizedBox(width: 8),
                        Text('ডেলিভারড'),
                      ],
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'cancelled',
                    child: Row(
                      children: [
                        Icon(Icons.cancel_outlined, size: 17, color: PartnerTheme.dangerRose),
                        SizedBox(width: 8),
                        Text('বাতিল করুন', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 13, color: mutedCol),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${order.address} (${order.distance})',
                  style: TextStyle(fontSize: 11.5, color: mutedCol),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            order.items.join(', '),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const Divider(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      PartnerFinanceService.formatTaka(order.totalAmount),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                      ),
                    ),
                    Text(
                      order.isPrepaid ? 'পরিশোধিত' : 'COD — ডেলিভারিতে আদায়',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: PartnerTheme.primaryEmerald,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _openOrderVoucher(order),
                icon: const Icon(Icons.receipt_long_outlined, size: 15),
                label: const Text(
                  'ভাউচার',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: () => _openCustomerReviewDialog(order),
                icon: Icon(
                  reviewRating != null
                      ? Icons.star_rounded
                      : Icons.rate_review_outlined,
                  size: 15,
                  color: const Color(0xFFD97706),
                ),
                label: Text(
                  reviewRating != null
                      ? '★ ${PartnerFinanceService.toBn(reviewRating)}'
                      : 'রিভিউ',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFD97706),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFD97706)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (order.status != OrderStatus.completed &&
                  order.status != OrderStatus.cancelled) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _confirmCancelOrder(order),
                    icon: const Icon(Icons.cancel_outlined, size: 15),
                    label: const Text(
                      'বাতিল',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PartnerTheme.dangerRose,
                      side: const BorderSide(color: PartnerTheme.dangerRose),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      minimumSize: const Size(0, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () async {
                      final ok = await PartnerFinanceService.advanceOrderStatus(
                        order,
                      );
                      if (!ok) return;
                      setState(() {});
                      widget.onOrdersUpdated();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      minimumSize: const Size(0, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      order.status == OrderStatus.pending
                          ? 'অ্যাকসেপ্ট ও প্যাক'
                          : (order.status == OrderStatus.packing
                                ? 'কুরিয়ারে পাঠান'
                                : 'ডেলিভারড ✓'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ] else if (order.status == OrderStatus.completed) ...[
                const Expanded(
                  child: Text(
                    '✓ ডেলিভারি সম্পন্ন',
                    style: TextStyle(
                      color: PartnerTheme.primaryEmerald,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ReturnScreen(isPurchaseReturn: false),
                    ),
                  ),
                  icon: const Icon(Icons.assignment_return_outlined, size: 14),
                  label: const Text(
                    'পণ্য ফেরত',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEA580C),
                    side: const BorderSide(color: Color(0xFFEA580C)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: const Size(0, 32),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ] else
                const Text(
                  '✕ অর্ডার বাতিল হয়েছে',
                  style: TextStyle(
                    color: PartnerTheme.dangerRose,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
