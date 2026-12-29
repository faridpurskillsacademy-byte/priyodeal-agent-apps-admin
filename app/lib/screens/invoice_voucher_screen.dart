import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import 'invoice_settings_screen.dart';

class InvoiceVoucherScreen extends StatefulWidget {
  final BusinessSaleInvoice invoice;
  final String customerAddress;
  final String shopPhone;
  final String shopEmail;

  const InvoiceVoucherScreen({
    super.key,
    required this.invoice,
    this.customerAddress = '',
    this.shopPhone = '',
    this.shopEmail = '',
  });

  @override
  State<InvoiceVoucherScreen> createState() => _InvoiceVoucherScreenState();
}

class _InvoiceVoucherScreenState extends State<InvoiceVoucherScreen> {
  String _paperSize = 'auto'; // 'auto', 'half_a4', 'a4'

  @override
  void initState() {
    super.initState();
    _loadInvoiceSettings();
  }

  Future<void> _loadInvoiceSettings() async {
    await InvoiceSettings.load();
    if (!mounted) return;
    setState(() {
      _paperSize = InvoiceSettings.defaultPaperSize == 'a5'
          ? 'half_a4'
          : InvoiceSettings.defaultPaperSize;
    });
  }

  String _formatDateOnly(DateTime d) {
    final day = PartnerFinanceService.toBn(d.day).padLeft(2, '০');
    final mon = PartnerFinanceService.toBn(d.month).padLeft(2, '০');
    final year = PartnerFinanceService.toBn(d.year);
    return '$day/$mon/$year';
  }

  String _sizeLabel(String key) {
    switch (key) {
      case 'half_a4':
        return 'অর্ধেক A4 (A5)';
      case 'a4':
        return 'A4';
      default:
        return 'অটো (মাপমতো)';
    }
  }

  String get _headerDisplayName {
    if (AuthService.isPersonalAccount) {
      final profileName = AuthService.cachedAccount?.name.trim() ?? '';
      if (profileName.isNotEmpty) return profileName;
    }
    return PartnerFinanceService.activeOutletName.split(' (').first;
  }

  String _buildShareText() {
    final inv = widget.invoice;
    final buf = StringBuffer();
    buf.writeln('ইনভয়েস #${inv.invoiceNo} • $_headerDisplayName');
    buf.writeln(
      inv.customerPhone.isEmpty || inv.customerPhone.contains('X')
          ? 'ক্রেতা: ${inv.customerName}'
          : 'ক্রেতা: ${inv.customerName} (${inv.customerPhone})',
    );
    buf.writeln('তারিখ: ${_formatDateOnly(inv.date)}');
    buf.writeln('--------------------');
    for (var i = 0; i < inv.items.length; i++) {
      final it = inv.items[i];
      final price = (it['price'] as num?)?.toDouble() ?? 0;
      final qty = (it['qty'] as num?)?.toDouble() ?? 1;
      buf.writeln('${PartnerFinanceService.toBn(i + 1)}. ${it['name']}${it['size'] != null ? ' (সাইজ ${it['size']})' : ''} (${qty.toInt()}×) = ${PartnerFinanceService.formatTaka(price * qty)}');
    }
    buf.writeln('--------------------');
    if (inv.discount > 0) buf.writeln('ছাড়: -${PartnerFinanceService.formatTaka(inv.discount)}');
    if (inv.deliveryCharge > 0) buf.writeln('ডেলিভারি চার্জ: +${PartnerFinanceService.formatTaka(inv.deliveryCharge)}');
    if (inv.vatAmount > 0) buf.writeln('ভ্যাট: +${PartnerFinanceService.formatTaka(inv.vatAmount)}');
    buf.writeln('মোট বিল: ${PartnerFinanceService.formatTaka(inv.total)}');
    buf.writeln('পরিশোধিত: ${PartnerFinanceService.formatTaka(inv.paidAmount)}');
    if (inv.dueAmount > 0) buf.writeln('বাকি: ${PartnerFinanceService.formatTaka(inv.dueAmount)}');
    return buf.toString();
  }

  void _openShareSheet() {
    Clipboard.setData(ClipboardData(text: _buildShareText()));
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ইনভয়েস শেয়ার (#${widget.invoice.invoiceNo})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF25D366), foregroundColor: Colors.white),
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${widget.invoice.customerName}-এর ইনভয়েস WhatsApp-এর জন্য কপি হয়েছে!')),
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 17),
                    label: const Text('WhatsApp'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('SMS পাঠানোর API এখনো আসেনি (API pending)')),
                      );
                    },
                    icon: const Icon(Icons.sms_outlined, size: 17),
                    label: const Text('SMS পাঠান'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPdf() async {
    final inv = widget.invoice;
    try {
      await ReportExport.sharePdf(
        title: 'ইনভয়েস #${inv.invoiceNo}',
        subtitle: '$_headerDisplayName • ক্রেতা: ${inv.customerName} ${inv.customerPhone}',
        headers: const ['পণ্য', 'পরিমাণ', 'দর (৳)', 'মোট (৳)'],
        rows: inv.items.map((it) {
          final qty = (it['qty'] as num?)?.toDouble() ?? 0;
          final price = (it['price'] as num?)?.toDouble() ?? 0;
          return [
            '${it['name'] ?? ''}${it['size'] != null ? ' (${it['size']})' : ''}',
            '$qty', price.toStringAsFixed(2), (qty * price).toStringAsFixed(2),
          ];
        }).toList(),
        totals: ['সর্বমোট: ${PartnerFinanceService.formatTaka(inv.total)}'],
        filePrefix: 'priyodeal-invoice-${inv.invoiceNo}',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('PDF তৈরি করা যায়নি: $e'),
        backgroundColor: PartnerTheme.dangerRose));
    }
  }

  void _printInvoice() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('প্রিন্ট করতে PDF বাটনে চাপ দিয়ে প্রিন্টার অ্যাপ বাছুন'),
        backgroundColor: PartnerTheme.primaryBlue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Items from the real order: prefer this invoice's items, else
    // the matching order from the API cache. Never invent lines.
    final cached = PartnerFinanceService.invoices
        .where((i) => i.invoiceNo == widget.invoice.invoiceNo)
        .firstOrNull;
    final inv = (widget.invoice.items.isEmpty &&
            cached != null &&
            cached.items.isNotEmpty)
        ? cached
        : widget.invoice;
    final shopName = _headerDisplayName;
    final items = inv.items;

    final isHalfA4 = _paperSize == 'half_a4';
    final hasExtraLines =
        inv.discount > 0 || inv.deliveryCharge > 0 || inv.vatAmount > 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: PartnerTheme.primaryIndigo,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('ইনভয়েস', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600)),
        actions: [
          PopupMenuButton<String>(
            initialValue: _paperSize,
            onSelected: (v) => setState(() => _paperSize = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'auto', child: Text('অটো (মাপমতো)')),
              PopupMenuItem(value: 'half_a4', child: Text('অর্ধেক A4 (A5)')),
              PopupMenuItem(value: 'a4', child: Text('A4')),
            ],
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _sizeLabel(_paperSize),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_drop_down_rounded, size: 18, color: Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: isHalfA4 ? 22 : 14, vertical: 16),
              child: Center(
                child: Container(
                  width: double.infinity,
                  constraints: BoxConstraints(
                    maxWidth: isHalfA4 ? 340 : 480,
                    minHeight: _paperSize == 'a4' ? 460 : 0,
                  ),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Color(0x160F172A), blurRadius: 14, offset: Offset(0, 4)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Minimalist Shop & Invoice Header (controlled by InvoiceSettings)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (InvoiceSettings.showLogo) ...[
                            Image.asset('assets/images/app_logo.png', width: 36, height: 36, fit: BoxFit.contain),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  shopName,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                ),
                                if (InvoiceSettings.showShopContact) ...[
                                  Text(
                                    InvoiceSettings.shopPhone.isNotEmpty
                                        ? InvoiceSettings.shopPhone
                                        : widget.shopPhone,
                                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                                  ),
                                  if (InvoiceSettings.shopAddress.isNotEmpty)
                                    Text(
                                      InvoiceSettings.shopAddress,
                                      style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                                    ),
                                ],
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '#${inv.invoiceNo}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: PartnerTheme.primaryIndigo),
                              ),
                              Text(
                                _formatDateOnly(inv.date),
                                style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                      ),

                      // 2. Clean Customer Strip
                      if (InvoiceSettings.showCustomerInfo) ...[
                        Row(
                          children: [
                            const Icon(Icons.person_outline_rounded, size: 15, color: Color(0xFF64748B)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                inv.customerName,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (inv.customerPhone.isNotEmpty && inv.customerPhone != '017XXXXXXXX')
                              Text(
                                inv.customerPhone,
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],

                      // 3. Clean Items Table
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Row(
                          children: [
                            SizedBox(width: 24, child: Text('ক্রম', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
                            Expanded(flex: 5, child: Text('পণ্যের নাম', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
                            Expanded(flex: 2, child: Text('পরিমাণ', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
                            Expanded(flex: 3, child: Text('মোট', textAlign: TextAlign.right, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...items.asMap().entries.map((entry) {
                        final idx = entry.key + 1;
                        final it = entry.value;
                        final price = (it['price'] as num?)?.toDouble() ?? 0;
                        final qty = (it['qty'] as num?)?.toDouble() ?? 1;
                        final lineTot = price * qty;
                        final qtyStr = qty == qty.roundToDouble()
                            ? PartnerFinanceService.toBn(qty.toInt())
                            : PartnerFinanceService.toBn(qty);
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: const BoxDecoration(
                            border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(PartnerFinanceService.toBn(idx), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                              ),
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(it['size'] != null ? '${it['name']} (সাইজ ${it['size']})' : '${it['name']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                                    Text(
                                      PartnerFinanceService.formatTaka(price),
                                      style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(qtyStr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  PartnerFinanceService.formatTaka(lineTot),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 12),

                      // 4. Clean Compact Totals (Only Essential Numbers)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: [
                            if (hasExtraLines)
                              _summaryRow('পণ্যের মূল্য', PartnerFinanceService.formatTaka(inv.subtotal)),
                            if (InvoiceSettings.showDiscount && inv.discount > 0)
                              _summaryRow('ছাড়', '-${PartnerFinanceService.formatTaka(inv.discount)}', valCol: const Color(0xFF059669)),
                            if (InvoiceSettings.showDeliveryCharge && inv.deliveryCharge > 0)
                              _summaryRow('ডেলিভারি চার্জ', '+${PartnerFinanceService.formatTaka(inv.deliveryCharge)}'),
                            if (inv.vatAmount > 0)
                              _summaryRow('ভ্যাট (VAT)', '+${PartnerFinanceService.formatTaka(inv.vatAmount)}'),
                            if (hasExtraLines)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 6),
                                child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                              ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('মোট বিল', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                                Text(
                                  PartnerFinanceService.formatTaka(inv.total),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: PartnerTheme.primaryIndigo),
                                ),
                              ],
                            ),
                            if (InvoiceSettings.showPaymentSummary && inv.dueAmount > 0) ...[
                              const SizedBox(height: 6),
                              _summaryRow('পরিশোধিত', PartnerFinanceService.formatTaka(inv.paidAmount), valCol: const Color(0xFF059669)),
                              _summaryRow('বাকি', PartnerFinanceService.formatTaka(inv.dueAmount), valCol: const Color(0xFFE11D48)),
                            ],
                          ],
                        ),
                      ),
                      if (InvoiceSettings.showSignature) ...[
                        const SizedBox(height: 22),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              children: [
                                SizedBox(width: 90, child: Divider(color: Color(0xFF94A3B8))),
                                Text('ক্রেতার স্বাক্ষর', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                              ],
                            ),
                            Column(
                              children: [
                                SizedBox(width: 90, child: Divider(color: Color(0xFF94A3B8))),
                                Text('বিক্রেতার স্বাক্ষর', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                              ],
                            ),
                          ],
                        ),
                      ],
                      if (InvoiceSettings.showFooterNote && InvoiceSettings.footerNote.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Center(
                          child: Text(
                            InvoiceSettings.footerNote,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 5. Clean Bottom Action Bar: শেয়ার | PDF | প্রিন্ট
          Container(
            padding: EdgeInsets.fromLTRB(14, 10, 14, MediaQuery.of(context).padding.bottom + 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: 'রসিদ শেয়ার করুন',
                    child: OutlinedButton.icon(
                      onPressed: _openShareSheet,
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text('শেয়ার', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _exportPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 17, color: Color(0xFFE11D48)),
                    label: const Text('PDF', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFFE11D48))),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Color(0xFFFDA4AF)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _printInvoice,
                    icon: const Icon(Icons.print_rounded, size: 17),
                    label: const Text('প্রিন্ট', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.primaryIndigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              icon: const Icon(Icons.home_rounded, size: 19),
              label: const Text(
                'হোমে ফিরে যান',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 46),
                foregroundColor: PartnerTheme.primaryBlue,
                side: const BorderSide(color: PartnerTheme.primaryBlue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String val, {Color? valCol}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569), fontWeight: FontWeight.w600)),
          Text(val, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: valCol ?? const Color(0xFF0F172A))),
        ],
      ),
    );
  }
}
