import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'invoice_voucher_screen.dart';
import '../widgets/size_stock.dart';

class PosSaleScreen extends StatefulWidget {
  const PosSaleScreen({super.key});

  @override
  State<PosSaleScreen> createState() => _PosSaleScreenState();
}

class _PosSaleScreenState extends State<PosSaleScreen> {
  final TextEditingController _customerNameCtrl = TextEditingController(
    text: 'সাধারণ ক্রেতা',
  );
  final TextEditingController _customerPhoneCtrl = TextEditingController();
  final TextEditingController _directSubtotalCtrl = TextEditingController();
  final TextEditingController _deliveryCtrl = TextEditingController(text: '0');
  final TextEditingController _discountCtrl = TextEditingController(text: '0');
  final TextEditingController _paidAmountCtrl = TextEditingController();

  final List<Map<String, dynamic>> _cartItems = [];
  bool _isCreditSale = false;
  bool _sendDueSms = false;
  bool _showItemPicker = false;
  String _accountType = 'cash'; // cash, mfs, bank
  bool _submitting = false;
  final String _idempotencyKey = 'pos-${DateTime.now().microsecondsSinceEpoch}';

  double get _cartSum => _cartItems.fold(
    0.0,
    (sum, item) => sum + (item['price'] as double) * (item['qty'] as double),
  );

  double get _subtotal =>
      double.tryParse(_directSubtotalCtrl.text.trim()) ?? _cartSum;
  double get _delivery => double.tryParse(_deliveryCtrl.text.trim()) ?? 0.0;
  double get _discount => double.tryParse(_discountCtrl.text.trim()) ?? 0.0;
  double get _total =>
      (_subtotal + _delivery - _discount).clamp(0.0, 99999999.0);
  double get _paidAmount => double.tryParse(_paidAmountCtrl.text.trim()) ?? 0.0;
  double get _dueAmount => (_total - _paidAmount).clamp(0.0, 99999999.0);

  void _syncAmountsFromCart() {
    if (_cartItems.isNotEmpty) {
      _directSubtotalCtrl.text = _cartSum.toStringAsFixed(0);
    }
    _syncPaidField();
  }

  void _syncPaidField() {
    setState(() {
      if (!_isCreditSale) {
        _paidAmountCtrl.text = _total > 0 ? _total.toStringAsFixed(0) : '';
      } else {
        _paidAmountCtrl.text = '0';
      }
    });
  }

  Future<void> _addProductToCart(BusinessProduct p) async {
    // Garments with size-wise stock: a size must be chosen first;
    // same product in different sizes = separate cart lines.
    String? size;
    if (p.hasSizeStock) {
      size = await showSizePickerDialog(
        context,
        p,
        cartQtyOf: (s) {
          final line = _cartItems.where(
            (i) => i['id'] == p.id && i['size'] == s,
          );
          return line.isEmpty ? 0 : (line.first['qty'] as double).round();
        },
      );
      if (size == null || !mounted) return;
    }
    setState(() {
      final idx = _cartItems.indexWhere(
        (i) => i['id'] == p.id && i['size'] == size,
      );
      if (idx != -1) {
        _cartItems[idx]['qty'] += 1.0;
      } else {
        _cartItems.add({
          'id': p.id,
          'name': p.name,
          'price': p.sellPrice,
          'qty': 1.0,
          'unit': p.unit,
          'size': ?size,
        });
      }
      _syncAmountsFromCart();
    });
  }

  void _completeSale() async {
    if (_submitting) return;
    if (_total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('দয়া করে বিক্রয় মূল্য লিখুন বা পণ্য যোগ করুন'),
        ),
      );
      return;
    }

    final custName = _customerNameCtrl.text.trim().isEmpty
        ? 'সাধারণ ক্রেতা'
        : _customerNameCtrl.text.trim();
    final custPhone = _customerPhoneCtrl.text.trim();
    final methodLabel = _accountType == 'cash'
        ? 'ক্যাশ'
        : (_accountType == 'mfs' ? 'বিকাশ / নগদ' : 'ব্যাংক');

    setState(() => _submitting = true);
    BusinessSaleInvoice inv;
    try {
      inv = await PartnerFinanceService.addSale(
        customerName: custName,
        customerPhone: custPhone,
        items: List<Map<String, dynamic>>.from(_cartItems),
        subtotal: _subtotal,
        discount: _discount,
        deliveryCharge: _delivery,
        total: _total,
        paidAmount: _paidAmount,
        dueAmount: _dueAmount,
        paymentMethod: methodLabel,
        accountType: _accountType,
        idempotencyKey: _idempotencyKey,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _submitting = false);
      ApiService.showNotice(e.message);
      return;
    }

    if (!mounted) return;
    if (_sendDueSms && _dueAmount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('SMS পাঠানোর API এখনো আসেনি (API pending)')),
      );
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => InvoiceVoucherScreen(invoice: inv)),
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final customers = PartnerFinanceService.parties
        .where((p) => p.type == 'customer')
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('নতুন বিক্রয় (POS ও ইনভয়েস)'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Cash', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Credit', style: TextStyle(fontSize: 11)),
                ),
              ],
              selected: {_isCreditSale},
              onSelectionChanged: (val) {
                setState(() => _isCreditSale = val.first);
                _syncPaidField();
              },
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Customer Pick Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'কাস্টমার নির্বাচন',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        PopupMenuButton<BusinessParty>(
                          child: const Text(
                            'তালিকা থেকে বাছুন ▾',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: PartnerTheme.primaryIndigo,
                            ),
                          ),
                          onSelected: (p) {
                            setState(() {
                              _customerNameCtrl.text = p.name;
                              _customerPhoneCtrl.text = p.phone;
                            });
                          },
                          itemBuilder: (_) => customers
                              .map(
                                (p) => PopupMenuItem(
                                  value: p,
                                  child: Text(
                                    '${p.name} (বাকি: ${PartnerFinanceService.formatTaka(p.dueBalance)})',
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customerNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'ক্রেতার নাম',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _customerPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(11),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'মোবাইল (১১ ডিজিট)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Optional Items Section (HisabPati pattern: আইটেম না দিলেও সরাসরি বিক্রয়!)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            '+ আইটেম যোগ করুন (না দিলেও হবে)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(
                            () => _showItemPicker = !_showItemPicker,
                          ),
                          icon: Icon(
                            _showItemPicker
                                ? Icons.expand_less
                                : Icons.add_circle_outline,
                            size: 16,
                          ),
                          label: Text(
                            _showItemPicker ? 'লুকান' : 'পণ্য বাছুন',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    if (_showItemPicker) ...[
                      const Divider(),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: PartnerFinanceService.products.map((p) {
                          return ActionChip(
                            label: Text(
                              '${p.name} (${PartnerFinanceService.formatTaka(p.sellPrice)})',
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            onPressed: () => _addProductToCart(p),
                          );
                        }).toList(),
                      ),
                    ],
                    if (_cartItems.isNotEmpty) ...[
                      const Divider(),
                      ..._cartItems.map(
                        (it) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            it['size'] != null
                                ? "${it['name']} (সাইজ ${it['size']})"
                                : it['name'],
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${PartnerFinanceService.formatTaka(it['price'])} × ${it['qty']} ${it['unit']}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: PartnerTheme.dangerRose,
                              size: 18,
                            ),
                            onPressed: () {
                              setState(() {
                                _cartItems.remove(it);
                                _syncAmountsFromCart();
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Billing Totals (Direct or Calculated)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _directSubtotalCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => _syncPaidField(),
                            decoration: const InputDecoration(
                              labelText: 'মোট মূল্য (৳)',
                              prefixText: '৳ ',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _deliveryCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => _syncPaidField(),
                            decoration: const InputDecoration(
                              labelText: 'ডেলিভারি চার্জ (৳)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _discountCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => _syncPaidField(),
                            decoration: const InputDecoration(
                              labelText: 'ডিসকাউন্ট (৳)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _paidAmountCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'পেলাম (৳)',
                              prefixText: '৳ ',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'সর্বমোট: ${PartnerFinanceService.formatTaka(_total)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'বাকি: ${PartnerFinanceService.formatTaka(_dueAmount)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: PartnerTheme.dangerRose,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text(
                            'ক্যাশ',
                            style: TextStyle(fontSize: 11),
                          ),
                          selected: _accountType == 'cash',
                          onSelected: (_) =>
                              setState(() => _accountType = 'cash'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text(
                            'বিকাশ/নগদ',
                            style: TextStyle(fontSize: 11),
                          ),
                          selected: _accountType == 'mfs',
                          onSelected: (_) =>
                              setState(() => _accountType = 'mfs'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text(
                            'ব্যাংক',
                            style: TextStyle(fontSize: 11),
                          ),
                          selected: _accountType == 'bank',
                          onSelected: (_) =>
                              setState(() => _accountType = 'bank'),
                        ),
                      ],
                    ),
                    CheckboxListTile(
                      value: _sendDueSms,
                      onChanged: (v) =>
                          setState(() => _sendDueSms = v ?? false),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'বাকির মেসেজ পাঠান',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _submitting ? null : _completeSale,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('সেভ করুন ও ইনভয়েস দেখুন →'),
            ),
          ],
        ),
      ),
    );
  }
}
