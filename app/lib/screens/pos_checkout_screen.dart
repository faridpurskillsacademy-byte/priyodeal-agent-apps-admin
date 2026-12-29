import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/calc.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';
import '../widgets/account_picker_sheet.dart';

class PosCheckoutScreen extends StatefulWidget {
  final Map<String, int> cart;

  const PosCheckoutScreen({super.key, required this.cart});

  @override
  State<PosCheckoutScreen> createState() => _PosCheckoutScreenState();
}

class _PosCheckoutScreenState extends State<PosCheckoutScreen> {
  int _step = 0; // 0 = শুধু কার্টের পণ্য দেখা ও এডিট, 1 = কাস্টমার, ডিসকাউন্ট, ডেলিভারি ও পেমেন্ট
  final Map<String, double> _customSellPrices = {};

  String _selectedCustomerId = 'walking';
  bool _customerPickerExpanded = false;
  final TextEditingController _custSearchCtrl = TextEditingController();
  String _custSearchQuery = '';
  bool _showDiscount = false;
  bool _isPercentDiscount = false; // false = ৳, true = %
  bool _showDeliveryCharge = false;
  String _payMode = 'paid'; // paid, due
  String _accType = 'cash'; // cash, mfs, bank
  PaymentAccount? _selectedAccount;
  bool _sendSms = false;
  bool _submitting = false;
  // One key per checkout: double-tap/retry cannot duplicate the sale.
  final String _idempotencyKey =
      'pos-${DateTime.now().microsecondsSinceEpoch}';

  final TextEditingController _discountCtrl = TextEditingController(text: '0');
  final TextEditingController _deliveryChargeCtrl = TextEditingController(text: '60');
  late final TextEditingController _paidCtrl;

  // Cart key: product id, or 'productId|SIZE' for garments (same
  // product in different sizes = separate cart lines).
  String _productIdOf(String key) => key.split('|').first;
  String? _sizeOf(String key) =>
      key.contains('|') ? key.split('|').last : null;
  String _keyOf(BusinessProduct p, String? size) =>
      size == null ? p.id : '${p.id}|$size';

  BusinessProduct _productOf(String key) => PartnerFinanceService.products
      .firstWhere((x) => x.id == _productIdOf(key));

  @override
  void initState() {
    super.initState();
    for (final key in widget.cart.keys) {
      final idx = PartnerFinanceService.products
          .indexWhere((p) => p.id == _productIdOf(key));
      if (idx != -1) {
        _customSellPrices[key] =
            PartnerFinanceService.products[idx].sellPrice;
      }
    }
    _paidCtrl = TextEditingController(text: _subtotal.toStringAsFixed(0));
  }

  double _unitPrice(String key, BusinessProduct p) =>
      _customSellPrices[key] ?? p.sellPrice;

  double get _subtotal => Calc.subtotal(widget.cart.entries.map((e) {
        final idx = PartnerFinanceService.products
            .indexWhere((p) => p.id == _productIdOf(e.key));
        return (
          price: idx == -1
              ? 0.0
              : _unitPrice(e.key, PartnerFinanceService.products[idx]),
          qty: e.value.toDouble(),
        );
      }));

  double get _computedDiscountTaka {
    if (!_showDiscount) return 0.0;
    final raw = double.tryParse(_discountCtrl.text.trim()) ?? 0.0;
    if (raw <= 0) return 0.0;
    return Calc.discountTaka(
        subtotal: _subtotal, value: raw, isPercent: _isPercentDiscount);
  }

  double get _computedDeliveryCharge {
    if (!_showDeliveryCharge) return 0.0;
    return (double.tryParse(_deliveryChargeCtrl.text.trim()) ?? 0.0).clamp(0.0, 999999.0);
  }

  double get _grandTotal => Calc.grandTotal(
      subtotal: _subtotal,
      discount: _computedDiscountTaka,
      delivery: _computedDeliveryCharge);

  void _syncPaidDefault() {
    if (_payMode == 'paid') {
      _paidCtrl.text = _grandTotal.toStringAsFixed(0);
    } else if (_payMode == 'due') {
      _paidCtrl.text = '0';
    }
  }

  void _adjustQty(BusinessProduct p, int delta, {String? size}) {
    final key = _keyOf(p, size);
    final cur = widget.cart[key] ?? 0;
    final maxAllowed = size != null
        ? (p.sizeStock[size] ?? 0).floor()
        : p.stock.floor();
    final next = (cur + delta).clamp(0, maxAllowed);
    setState(() {
      if (next <= 0) {
        widget.cart.remove(key);
        _customSellPrices.remove(key);
      } else {
        widget.cart[key] = next;
      }
      _syncPaidDefault();
    });
    if (widget.cart.isEmpty && mounted) {
      Navigator.pop(context);
    }
  }

  void _removeItem(BusinessProduct p, {String? size}) {
    final key = _keyOf(p, size);
    setState(() {
      widget.cart.remove(key);
      _customSellPrices.remove(key);
      _syncPaidDefault();
    });
    if (widget.cart.isEmpty && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _editCartItemDialog(BusinessProduct p, {String? size}) async {
    final key = _keyOf(p, size);
    final maxStock = size != null ? (p.sizeStock[size] ?? 0) : p.stock;
    final curQty = widget.cart[key] ?? 1;
    final curPrice = _unitPrice(key, p);
    final qtyCtrl = TextEditingController(text: curQty.toString());
    final priceCtrl = TextEditingController(text: curPrice.toStringAsFixed(0));

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(size != null ? '${p.name} (সাইজ $size)' : p.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'পরিমাণ (${p.unit}) — সর্বোচ্চ ${PartnerFinanceService.toBn(maxStock)}',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'একক বিক্রয়মূল্য (৳)',
                prefixText: '৳ ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () {
              final q = (int.tryParse(qtyCtrl.text.trim()) ?? curQty).clamp(1, maxStock.floor().clamp(1, 999999));
              final pr = (double.tryParse(priceCtrl.text.trim()) ?? curPrice).clamp(0.0, 9999999.0);
              setState(() {
                widget.cart[key] = q;
                _customSellPrices[key] = pr;
                _syncPaidDefault();
              });
              Navigator.pop(ctx);
            },
            child: const Text('আপডেট ✓'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _custSearchCtrl.dispose();
    _discountCtrl.dispose();
    _deliveryChargeCtrl.dispose();
    _paidCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFromPhonebook() async {
    try {
      final perm = await FlutterContacts.permissions.request(PermissionType.read);
      if (perm != PermissionStatus.granted && perm != PermissionStatus.limited) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ফোনবুক অ্যাক্সেসের অনুমতি প্রয়োজন')),
          );
        }
        return;
      }
      final picked = await FlutterContacts.native.showPicker();
      if (picked == null || !mounted) return;
      final contact = (picked.id != null && picked.id!.isNotEmpty)
          ? (await FlutterContacts.get(
                picked.id!,
                properties: {ContactProperty.name, ContactProperty.phone},
              ) ??
              picked)
          : picked;
      if (!mounted) return;
      final name = (contact.displayName ?? '').trim();
      final rawPhone = contact.phones.isNotEmpty
          ? contact.phones.first.number.replaceAll(RegExp(r'[^0-9]'), '')
          : '';
      final phone = rawPhone.length > 11
          ? rawPhone.substring(rawPhone.length - 11)
          : rawPhone;
      if (name.isEmpty && phone.isEmpty) return;

      final existing = PartnerFinanceService.parties.where(
        (p) =>
            p.type == 'customer' &&
            ((phone.isNotEmpty && p.phone.contains(phone)) ||
                (name.isNotEmpty && p.name.toLowerCase() == name.toLowerCase())),
      );
      if (existing.isNotEmpty) {
        setState(() {
          _selectedCustomerId = existing.first.id;
          _customerPickerExpanded = false;
        });
        return;
      }

      final beforeIds = PartnerFinanceService.parties
          .where((p) => p.type == 'customer')
          .map((p) => p.id)
          .toSet();
      await PartnerFinanceService.addParty(
        type: 'customer',
        name: name.isNotEmpty ? name : phone,
        phone: phone,
      );
      if (!mounted) return;
      final latest = PartnerFinanceService.parties
          .where((p) => p.type == 'customer')
          .toList();
      final added = latest.where((p) => !beforeIds.contains(p.id)).firstOrNull;
      if (added != null) {
        setState(() {
          _selectedCustomerId = added.id;
          _customerPickerExpanded = false;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ফোনবুক থেকে কন্টাক্ট নেওয়া যায়নি')),
        );
      }
    }
  }

  Future<void> _addQuickCustomer() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('নতুন কাস্টমার যোগ', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'কাস্টমারের নাম *', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              decoration: const InputDecoration(labelText: 'মোবাইল নম্বর (১১ ডিজিট)', border: OutlineInputBorder(), isDense: true),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () async {
              final cname = nameCtrl.text.trim();
              if (cname.isEmpty) return;
              await PartnerFinanceService.addParty(
                type: 'customer',
                name: cname,
                phone: phoneCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
    final latest = PartnerFinanceService.parties.where((p) => p.type == 'customer').toList();
    if (latest.isNotEmpty && mounted) {
      setState(() => _selectedCustomerId = latest.first.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final customers = PartnerFinanceService.parties.where((p) => p.type == 'customer').toList();
    final entries = widget.cart.entries.where((e) => e.value > 0).toList();
    final totalItems = entries.fold(0, (s, e) => s + e.value);

    final subtotal = _subtotal;
    final discountTaka = _computedDiscountTaka;
    final deliveryCharge = _computedDeliveryCharge;
    final total = _grandTotal;
    final paid = double.tryParse(_paidCtrl.text.trim()) ?? 0.0;
    final due = Calc.due(total: total, paid: paid);
    final change = Calc.change(total: total, paid: paid);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_step == 1) {
              setState(() => _step = 0);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_step == 0 ? 'কার্টের পণ্য তালিকা' : 'ক্রেতা ও বিল চেকআউট', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Text('${PartnerFinanceService.toBn(totalItems)}টি পণ্য • ${PartnerFinanceService.activeOutletName}', style: TextStyle(fontSize: 10.5, color: mutedCol)),
          ],
        ),
        actions: [
          if (_step == 0)
            TextButton(
              onPressed: () {
                widget.cart.clear();
                Navigator.pop(context);
              },
              child: const Text('খালি করুন', style: TextStyle(color: PartnerTheme.dangerRose, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: Column(
        children: [
          // STEP 0: Dedicated Minimalist Cart Products Interface (Only Products + Edit)
          if (_step == 0)
            Expanded(
              child: ListView.separated(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                itemCount: entries.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == entries.length) {
                    return OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('আরও পণ্য যোগ করুন', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    );
                  }
                  final e = entries[i];
                  final p = _productOf(e.key);
                  final lineSize = _sizeOf(e.key);
                  final unitP = _unitPrice(e.key, p);
                  final lineTot = unitP * e.value;
                  final imgPath = (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                      ? p.imageAsset!
                      : PartnerFinanceService.defaultImageForProduct(p.name, p.category);

                  return InkWell(
                    onTap: () => _editCartItemDialog(p, size: lineSize),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF6F9FC),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ProductImageThumb(imagePath: imgPath),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(lineSize != null ? '${p.name} (সাইজ $lineSize)' : p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Text('${PartnerFinanceService.formatTaka(unitP)} / ${p.unit}', style: TextStyle(fontSize: 11, color: mutedCol, fontWeight: FontWeight.w600)),
                                    const SizedBox(width: 6),
                                    const Text('এডিট ✎', style: TextStyle(fontSize: 10, color: PartnerTheme.primaryBlue, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text('মোট: ${PartnerFinanceService.formatTaka(lineTot)}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              InkWell(
                                onTap: () => _removeItem(p, size: lineSize),
                                child: Icon(Icons.delete_outline_rounded, size: 18, color: mutedCol),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5FB),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => _adjustQty(p, -1, size: lineSize),
                                      child: const Padding(
                                        padding: EdgeInsets.all(4),
                                        child: Icon(Icons.remove, size: 16, color: PartnerTheme.primaryBlue),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      child: Text(PartnerFinanceService.toBn(e.value), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                                    ),
                                    InkWell(
                                      onTap: () => _adjustQty(p, 1, size: lineSize),
                                      child: const Padding(
                                        padding: EdgeInsets.all(4),
                                        child: Icon(Icons.add, size: 16, color: PartnerTheme.primaryBlue),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            )
          // STEP 1: Clean & Minimalist Offline POS Checkout (Customer, Discount, Optional Delivery, Payment)
          else
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Same-Page Customer Picker + Phonebook + Quick Add (No Page Navigation!)
                    Builder(
                      builder: (_) {
                        final selectedCust = _selectedCustomerId == 'walking'
                            ? null
                            : customers.cast<BusinessParty?>().firstWhere(
                                  (c) => c?.id == _selectedCustomerId,
                                  orElse: () => null,
                                );
                        final cq = _custSearchQuery.toLowerCase();
                        final matchingCustomers = customers.where((c) {
                          if (cq.isEmpty) return true;
                          return c.name.toLowerCase().contains(cq) ||
                              c.phone.toLowerCase().contains(cq);
                        }).toList();

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _customerPickerExpanded
                                  ? PartnerTheme.primaryBlue
                                  : borderCol,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _custSearchCtrl,
                                      onTap: () {
                                        if (!_customerPickerExpanded) {
                                          setState(() => _customerPickerExpanded = true);
                                        }
                                      },
                                      onChanged: (v) => setState(() {
                                        _custSearchQuery = v.trim();
                                        _customerPickerExpanded = true;
                                      }),
                                      decoration: InputDecoration(
                                        hintText: selectedCust != null
                                            ? '${selectedCust.name} (${selectedCust.phone})'
                                            : 'ক্রেতা খুঁজুন (সাধারণ ক্রেতা / নাম / ফোন)...',
                                        hintStyle: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: selectedCust != null
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: selectedCust != null
                                              ? PartnerTheme.primaryBlue
                                              : mutedCol,
                                        ),
                                        prefixIcon: const Icon(
                                          Icons.search_rounded,
                                          size: 19,
                                          color: PartnerTheme.primaryBlue,
                                        ),
                                        suffixIcon: (_custSearchQuery.isNotEmpty ||
                                                selectedCust != null ||
                                                _customerPickerExpanded)
                                            ? IconButton(
                                                icon: Icon(
                                                  (_custSearchQuery.isNotEmpty ||
                                                          selectedCust != null)
                                                      ? Icons.close_rounded
                                                      : Icons.keyboard_arrow_up_rounded,
                                                  size: 18,
                                                  color: mutedCol,
                                                ),
                                                onPressed: () => setState(() {
                                                  if (_custSearchQuery.isNotEmpty ||
                                                      selectedCust != null) {
                                                    _custSearchCtrl.clear();
                                                    _custSearchQuery = '';
                                                    _selectedCustomerId = 'walking';
                                                  } else {
                                                    _customerPickerExpanded = false;
                                                  }
                                                }),
                                              )
                                            : null,
                                        filled: true,
                                        fillColor: isDark
                                            ? const Color(0xFF1E293B)
                                            : const Color(0xFFF6F9FC),
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 12,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: borderCol),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(
                                            color: selectedCust != null
                                                ? PartnerTheme.primaryBlue
                                                    .withValues(alpha: 0.45)
                                                : borderCol,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: 'ফোনবুক থেকে বাছুন',
                                    child: InkWell(
                                      onTap: _pickFromPhonebook,
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        width: 44,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: PartnerTheme.primaryEmerald
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: PartnerTheme.primaryEmerald
                                                .withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: const Icon(
                                            Icons.contacts_rounded,
                                            size: 20,
                                            color: PartnerTheme.primaryEmerald),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: 'নতুন কাস্টমার যোগ',
                                    child: InkWell(
                                      onTap: _addQuickCustomer,
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        width: 44,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: PartnerTheme.primaryBlue
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: PartnerTheme.primaryBlue
                                                .withValues(alpha: 0.3),
                                          ),
                                        ),
                                        child: const Icon(
                                            Icons.person_add_alt_1_rounded,
                                            size: 20,
                                            color: PartnerTheme.primaryBlue),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeInOut,
                                child: _customerPickerExpanded
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                  maxHeight: 210),
                                              child: ListView(
                                                shrinkWrap: true,
                                                children: [
                                                  ListTile(
                                                    dense: true,
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    leading: Icon(
                                                      _selectedCustomerId ==
                                                              'walking'
                                                          ? Icons
                                                              .check_circle_rounded
                                                          : Icons
                                                              .person_outline_rounded,
                                                      size: 18,
                                                      color:
                                                          PartnerTheme.primaryBlue,
                                                    ),
                                                    title: const Text(
                                                      'সাধারণ ক্রেতা (Walk-in)',
                                                      style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w600),
                                                    ),
                                                    onTap: () => setState(() {
                                                      _selectedCustomerId =
                                                          'walking';
                                                      _customerPickerExpanded =
                                                          false;
                                                    }),
                                                  ),
                                                  ...matchingCustomers.map(
                                                    (c) => ListTile(
                                                      dense: true,
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      leading: Icon(
                                                        _selectedCustomerId ==
                                                                c.id
                                                            ? Icons
                                                                .check_circle_rounded
                                                            : Icons
                                                                .account_circle_outlined,
                                                        size: 18,
                                                        color:
                                                            _selectedCustomerId ==
                                                                    c.id
                                                                ? PartnerTheme
                                                                    .primaryBlue
                                                                : mutedCol,
                                                      ),
                                                      title: Text(
                                                        c.name,
                                                        style: const TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w700),
                                                      ),
                                                      subtitle: c.phone.isNotEmpty
                                                          ? Text(
                                                              c.phone,
                                                              style: TextStyle(
                                                                  fontSize: 11,
                                                                  color:
                                                                      mutedCol),
                                                            )
                                                          : null,
                                                      onTap: () => setState(() {
                                                        _selectedCustomerId =
                                                            c.id;
                                                        _customerPickerExpanded =
                                                            false;
                                                      }),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // 2. Clean Payment Card (Screenshot-style 3-pill Provider + Conditional Bank/MFS Picker)
                    Container(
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
                              _paySeg('paid', 'নগদ', borderCol),
                              const SizedBox(width: 8),
                              _paySeg('due', 'বাকি', borderCol),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _paidCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              labelText: 'পেলাম (৳)',
                              floatingLabelAlignment: FloatingLabelAlignment.center,
                              prefixText: '৳ ',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('প্রদানকারী / মাধ্যম', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: mutedCol)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _accPill('cash', 'ক্যাশ', cardBg, borderCol),
                              const SizedBox(width: 6),
                              _accPill('bank', 'ব্যাংক', cardBg, borderCol),
                              const SizedBox(width: 6),
                              _accPill('mfs', 'মোবাইল ব্যাংকিং', cardBg, borderCol),
                            ],
                          ),
                          // Conditional Bank / Mobile Banking Account Selector (Hidden when ক্যাশ!)
                          if (_accType != 'cash') ...[
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: () async {
                                final picked = await showPaymentAccountPicker(
                                  context: context,
                                  providerType: _accType,
                                  currentSelection: _selectedAccount,
                                );
                                if (picked != null && mounted) {
                                  setState(() => _selectedAccount = picked);
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _selectedAccount != null ? const Color(0xFF28559A) : borderCol,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (_selectedAccount != null)
                                      buildAccountBrandLogo(_selectedAccount!, _accType == 'bank', size: 32)
                                    else
                                      Icon(
                                        _accType == 'bank' ? Icons.account_balance_rounded : Icons.phone_android_rounded,
                                        size: 20,
                                        color: const Color(0xFF28559A),
                                      ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _selectedAccount != null
                                            ? '${_selectedAccount!.name} (${PartnerFinanceService.formatTaka(_selectedAccount!.balance)})'
                                            : (_accType == 'bank' ? 'ব্যাংকের নাম নির্বাচন করুন *' : 'মোবাইল ব্যাংকিংয়ের নাম নির্বাচন করুন *'),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: _selectedAccount != null ? FontWeight.w700 : FontWeight.w500,
                                          color: _selectedAccount != null ? null : mutedCol,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Icon(Icons.chevron_right_rounded, color: mutedCol),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 3. Compact Optional Extras (Delivery Charge -> Discount -> SMS)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: (_showDeliveryCharge || _showDiscount) ? PartnerTheme.primaryBlue : borderCol),
                      ),
                      child: Column(
                        children: [
                          Material(
                            type: MaterialType.transparency,
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text('ডেলিভারি চার্জ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              value: _showDeliveryCharge,
                              onChanged: (v) => setState(() {
                                _showDeliveryCharge = v;
                                _syncPaidDefault();
                              }),
                            ),
                          ),
                          if (_showDeliveryCharge) ...[
                            const Divider(height: 6),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _deliveryChargeCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(_syncPaidDefault),
                              decoration: InputDecoration(
                                labelText: 'ডেলিভারি চার্জ (৳)',
                                prefixText: '৳ ',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [0, 60, 100, 120].map((v) => ActionChip(
                                label: Text('৳${PartnerFinanceService.toBn(v)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                onPressed: () => setState(() {
                                  _deliveryChargeCtrl.text = v.toString();
                                  _syncPaidDefault();
                                }),
                              )).toList(),
                            ),
                            const SizedBox(height: 6),
                          ],
                          Divider(height: 1, color: borderCol),
                          // Discount Toggle (ছাড় যোগ করুন) right below Delivery Charge, with ৳ / % icon inside the field
                          Material(
                            type: MaterialType.transparency,
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text('ডিসকাউন্ট', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              value: _showDiscount,
                              onChanged: (v) => setState(() {
                                _showDiscount = v;
                                _syncPaidDefault();
                              }),
                            ),
                          ),
                          if (_showDiscount) ...[
                            const Divider(height: 6),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _discountCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(_syncPaidDefault),
                              decoration: InputDecoration(
                                labelText: 'ছাড়',
                                prefixIcon: const Icon(Icons.local_offer_outlined, size: 17),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                isDense: true,
                                suffixIcon: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _discIconBtn(
                                        symbol: '৳',
                                        active: !_isPercentDiscount,
                                        onTap: () => setState(() {
                                          _isPercentDiscount = false;
                                          _syncPaidDefault();
                                        }),
                                      ),
                                      const SizedBox(width: 4),
                                      _discIconBtn(
                                        symbol: '%',
                                        active: _isPercentDiscount,
                                        onTap: () => setState(() {
                                          _isPercentDiscount = true;
                                          _syncPaidDefault();
                                        }),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (discountTaka > 0) ...[
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '-${PartnerFinanceService.formatTaka(discountTaka)}',
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: PartnerTheme.primaryEmerald),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                          ],
                          Divider(height: 1, color: borderCol),
                          Material(
                            type: MaterialType.transparency,
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text('রসিদ SMS পাঠান', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              value: _sendSms,
                              onChanged: (v) => setState(() => _sendSms = v),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Pinned Bottom Minimalist Summary + Action Button
          Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(top: BorderSide(color: borderCol)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _step == 0
                              ? 'সর্বমোট (${PartnerFinanceService.toBn(totalItems)}টি পণ্য)'
                              : (_showDeliveryCharge && deliveryCharge > 0
                                  ? 'সর্বমোট বিল (ডেলিভারি +৳${PartnerFinanceService.toBn(deliveryCharge)})'
                                  : 'সর্বমোট বিল'),
                          style: TextStyle(fontSize: 11, color: mutedCol),
                        ),
                        Text(PartnerFinanceService.formatTaka(_step == 0 ? subtotal : total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    if (_step == 1)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(change > 0 ? 'ফেরত দিতে হবে' : 'বাকি থাকবে', style: TextStyle(fontSize: 11, color: mutedCol)),
                          Text(
                            PartnerFinanceService.formatTaka(change > 0 ? change : due),
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: due > 0 ? PartnerTheme.dangerRose : PartnerTheme.primaryEmerald),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_step == 0)
                  ElevatedButton(
                    onPressed: () {
                      _syncPaidDefault();
                      setState(() => _step = 1);
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('পরবর্তী ধাপ: ক্রেতা ও পেমেন্ট →', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  )
                else
                  ElevatedButton(
                    onPressed: _submitting
                        ? null
                        : () async {
                      if (_submitting) return;
                      final reviewLines = entries.map((e) {
                        final prod = _productOf(e.key);
                        final unitP = _unitPrice(e.key, prod);
                        final lineSize = _sizeOf(e.key);
                        return (
                          name: lineSize != null
                              ? '${prod.name} (সাইজ $lineSize)'
                              : prod.name,
                          qty: e.value,
                          unit: prod.unit,
                          lineTotal: unitP * e.value,
                        );
                      }).toList();

                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                          contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                          title: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.primaryBlue.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.receipt_long_rounded,
                                  color: PartnerTheme.primaryBlue,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'বিক্রি নিশ্চিত করুন',
                                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          content: SizedBox(
                            width: MediaQuery.of(ctx).size.width,
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'পণ্যের তালিকা (${PartnerFinanceService.toBn(totalItems)}টি):',
                                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedCol),
                                  ),
                                  const SizedBox(height: 8),
                                  ...reviewLines.map((line) => Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 5),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${line.name} (${PartnerFinanceService.toBn(line.qty)} ${line.unit})',
                                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              PartnerFinanceService.formatTaka(line.lineTotal),
                                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                      )),
                                  const Divider(height: 22),
                                  if (discountTaka > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text('ছাড়', style: TextStyle(fontSize: 14)),
                                          Text('-${PartnerFinanceService.formatTaka(discountTaka)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: PartnerTheme.primaryEmerald)),
                                        ],
                                      ),
                                    ),
                                  if (deliveryCharge > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text('ডেলিভারি চার্জ', style: TextStyle(fontSize: 14)),
                                          Text('+${PartnerFinanceService.formatTaka(deliveryCharge)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                        ],
                                      ),
                                    ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('সর্বমোট বিল', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                      Text(PartnerFinanceService.formatTaka(total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue)),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('পরিশোধ (${_selectedAccount?.name ?? (_accType == 'cash' ? 'ক্যাশ' : _accType == 'bank' ? 'ব্যাংক' : 'মোবাইল ব্যাংকিং')})', style: TextStyle(fontSize: 14, color: mutedCol, fontWeight: FontWeight.w600)),
                                      Text(PartnerFinanceService.formatTaka(paid), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: PartnerTheme.primaryEmerald)),
                                    ],
                                  ),
                                  if (due > 0) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('বাকি থাকবে', style: TextStyle(fontSize: 14, color: mutedCol, fontWeight: FontWeight.w600)),
                                        Text(PartnerFinanceService.formatTaka(due), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: PartnerTheme.dangerRose)),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          actions: [
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 46),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    child: const Text('না', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: ElevatedButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: PartnerTheme.primaryBlue,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 46),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    child: const Text('হ্যাঁ, নিশ্চিত', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || _submitting) return;
                      setState(() => _submitting = true);

                      String cname = 'সাধারণ ক্রেতা';
                      String cphone = ''; // walk-in: no placeholder phone
                      if (_selectedCustomerId != 'walking') {
                        final p = customers.firstWhere((c) => c.id == _selectedCustomerId);
                        cname = p.name;
                        cphone = p.phone;
                      }
                      final saleItems = entries.map((e) {
                        final prod = _productOf(e.key);
                        final unitP = _unitPrice(e.key, prod);
                        final lineSize = _sizeOf(e.key);
                        return {
                          'id': prod.id,
                          'name': prod.name,
                          'price': unitP,
                          'qty': e.value.toDouble(),
                          'unit': prod.unit,
                          'size': ?lineSize,
                        };
                      }).toList();

                      BusinessSaleInvoice inv;
                      try {
                        inv = await PartnerFinanceService.addSale(
                        customerName: cname,
                        customerPhone: cphone,
                        items: saleItems,
                        subtotal: subtotal,
                        discount: discountTaka,
                        deliveryCharge: deliveryCharge,
                        total: total,
                        paidAmount: paid,
                        dueAmount: due,
                        paymentMethod: _selectedAccount != null
                            ? _selectedAccount!.name
                            : (_accType == 'cash' ? 'ক্যাশ' : (_accType == 'mfs' ? 'মোবাইল ব্যাংকিং' : 'ব্যাংক')),
                          accountType: _accType,
                          accountId: _selectedAccount?.id,
                          idempotencyKey: _idempotencyKey,
                        );
                      } on ApiException catch (e) {
                        if (mounted) setState(() => _submitting = false);
                        ApiService.showNotice(e.message);
                        return;
                      }

                      if (!context.mounted) return;
                      Navigator.pop(context, {
                        'invoice': inv,
                        'sendSms': _sendSms,
                        'address': '',
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text(
                      'বিক্রি সম্পন্ন করুন ও রসিদ দেখুন ✓',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _accPill(String type, String label, Color cardBg, Color borderCol) {
    final active = _accType == type;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _accType = type;
          if (type == 'cash' || _selectedAccount?.type != type) {
            _selectedAccount = null;
          }
        }),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF28559A).withValues(alpha: 0.14) : cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? const Color(0xFF1D438A) : borderCol,
              width: active ? 1.5 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: active ? const Color(0xFF1D438A) : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _discIconBtn({required String symbol, required bool active, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? PartnerTheme.primaryBlue : PartnerTheme.primaryBlue.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          symbol,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : PartnerTheme.primaryBlue,
          ),
        ),
      ),
    );
  }

  Widget _paySeg(String mode, String label, Color borderCol) {
    final sel = _payMode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _payMode = mode;
          _syncPaidDefault();
        }),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: sel ? PartnerTheme.primaryBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: sel ? PartnerTheme.primaryBlue : borderCol),
          ),
          alignment: Alignment.center,
          child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : Colors.grey)),
        ),
      ),
    );
  }
}
