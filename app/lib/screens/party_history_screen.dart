import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/account_picker_sheet.dart';
import 'dena_pawna_screen.dart';

class PartyHistoryScreen extends StatefulWidget {
  final BusinessParty party;

  const PartyHistoryScreen({super.key, required this.party});

  @override
  State<PartyHistoryScreen> createState() => _PartyHistoryScreenState();
}

class _PartyHistoryScreenState extends State<PartyHistoryScreen> {
  final TextEditingController _dilamCtrl = TextEditingController();
  final TextEditingController _pelamCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _paymentMethod = 'cash'; // cash, bank, mfs
  PaymentAccount? _selectedAccount;
  bool _sendTallyMessage = true;
  bool _hasPhotoReceipt = false;
  String? _photoPath;
  final ImagePicker _imagePicker = ImagePicker();
  final bool _showHistory = false;
  final String _datePreset = 'all';
  DateTimeRange? _customRange;

  static const List<String> _bnMonths = [
    'জানুয়ারি',
    'ফেব্রুয়ারি',
    'মার্চ',
    'এপ্রিল',
    'মে',
    'জুন',
    'জুলাই',
    'আগস্ট',
    'সেপ্টেম্বর',
    'অক্টোবর',
    'নভেম্বর',
    'ডিসেম্বর',
  ];

  bool get _isSupplier => widget.party.type == 'supplier';

  @override
  void dispose() {
    _dilamCtrl.dispose();
    _pelamCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) {
      return parts.first.length >= 2 ? parts.first.substring(0, 2).toUpperCase() : parts.first.toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String _shortBnDate(DateTime d) =>
      '${PartnerFinanceService.toBn(d.day)} ${_bnMonths[d.month - 1]}';

  ({DateTime? start, DateTime? end}) _resolveDateBounds(DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    switch (_datePreset) {
      case 'today':
        return (start: todayStart, end: todayEnd);
      case 'yesterday':
        final y = todayStart.subtract(const Duration(days: 1));
        return (start: y, end: DateTime(y.year, y.month, y.day, 23, 59, 59, 999));
      case 'week':
        return (start: todayStart.subtract(const Duration(days: 6)), end: todayEnd);
      case 'month':
        return (start: DateTime(now.year, now.month, 1), end: todayEnd);
      case 'custom':
        if (_customRange != null) {
          final s = DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day);
          final e = DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day, 23, 59, 59, 999);
          return (start: s, end: e);
        }
        return (start: null, end: null);
      default:
        return (start: null, end: null);
    }
  }

  Future<void> _pickReceiptPhoto() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ছবি / রশিদ যুক্ত করুন',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: PartnerTheme.primaryBlue),
                title: const Text('গ্যালারি থেকে ছবি বা রশিদ নিন'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined,
                    color: PartnerTheme.primaryEmerald),
                title: const Text('ক্যামেরা দিয়ে ছবি তুলুন'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              if (_photoPath != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: PartnerTheme.dangerRose),
                  title: const Text('সংযুক্ত ছবি সরান',
                      style: TextStyle(color: PartnerTheme.dangerRose)),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      setState(() {
        _photoPath = null;
        _hasPhotoReceipt = false;
      });
      return;
    }
    try {
      final picked = await _imagePicker.pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 80,
      );
      if (picked != null && mounted) {
        setState(() {
          _photoPath = picked.path;
          _hasPhotoReceipt = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('রসিদ/ছবি সফলভাবে সংযুক্ত হয়েছে!'),
            backgroundColor: PartnerTheme.primaryEmerald,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ছবি নেওয়া যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
  }

  Future<void> _pickEntryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 2),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submitEntry() async {
    final dilamAmt = double.tryParse(_dilamCtrl.text.trim()) ?? 0;
    final pelamAmt = double.tryParse(_pelamCtrl.text.trim()) ?? 0;
    if (dilamAmt <= 0 && pelamAmt <= 0) return;

    final previousDue = widget.party.dueBalance;
    final rawNote = _noteCtrl.text.trim();
    final noteWithPhoto = _hasPhotoReceipt
        ? (rawNote.isEmpty ? 'রসিদ ছবি সংযুক্ত' : '$rawNote (ছবি সংযুক্ত)')
        : rawNote;

    var ok = true;
    if (!_isSupplier) {
      if (dilamAmt > 0) {
        ok = await PartnerFinanceService.recordPartyNewCredit(
          partyId: widget.party.id,
          amount: dilamAmt,
          isSupplierCredit: false,
          note: noteWithPhoto.isEmpty ? 'দিলাম/বেচা (বাকি)' : noteWithPhoto,
          timestamp: _selectedDate,
        );
      }
      if (pelamAmt > 0) {
        ok = await PartnerFinanceService.recordDuePayment(
          partyId: widget.party.id,
          amount: pelamAmt,
          isSupplierPayment: false,
          accountType: _paymentMethod,
          accountId: _paymentMethod == 'cash' ? null : _selectedAccount?.id,
          note: noteWithPhoto.isEmpty ? 'পেলাম (বাকি আদায়)' : noteWithPhoto,
          timestamp: _selectedDate,
        );
      }
    } else {
      // Supplier: দিলাম = পরিশোধ, পেলাম = মাল/বাকি নিলাম
      if (dilamAmt > 0) {
        ok = await PartnerFinanceService.recordDuePayment(
          partyId: widget.party.id,
          amount: dilamAmt,
          isSupplierPayment: true,
          accountType: _paymentMethod,
          accountId: _paymentMethod == 'cash' ? null : _selectedAccount?.id,
          note: noteWithPhoto.isEmpty ? 'দিলাম (সাপ্লায়ার পরিশোধ)' : noteWithPhoto,
          timestamp: _selectedDate,
        );
      }
      if (pelamAmt > 0) {
        ok = await PartnerFinanceService.recordPartyNewCredit(
          partyId: widget.party.id,
          amount: pelamAmt,
          isSupplierCredit: true,
          note: noteWithPhoto.isEmpty ? 'পেলাম (মাল বাকি ক্রয়)' : noteWithPhoto,
          timestamp: _selectedDate,
        );
      }
    }

    if (!mounted || !ok) return;
    final voucherDate = _selectedDate;
    final voucherNote = noteWithPhoto;
    final currentDue = widget.party.dueBalance;
    final attachedPhoto = _photoPath;
    final shouldSendSms = _sendTallyMessage;
    _dilamCtrl.clear();
    _pelamCtrl.clear();
    _noteCtrl.clear();
    setState(() {
      _hasPhotoReceipt = false;
      _photoPath = null;
    });

    if (shouldSendSms) {
      final prevLabel = (_isSupplier ? previousDue > 0 : previousDue >= 0)
          ? 'পূর্বের পাবো'
          : 'পূর্বের দেবো';
      final currLabel = (_isSupplier ? currentDue > 0 : currentDue >= 0)
          ? 'বর্তমান পাবো'
          : 'বর্তমান দেবো';
      final smsBuf = StringBuffer()
        ..writeln('${PartnerFinanceService.activeOutletName} — লেনদেন SMS')
        ..writeln('${widget.party.name}${widget.party.phone.isNotEmpty ? ' (${widget.party.phone})' : ''}')
        ..writeln('তারিখ: ${PartnerFinanceService.formatBnDateTime(voucherDate)}')
        ..writeln('$prevLabel: ${PartnerFinanceService.formatTaka(previousDue.abs())}');
      if (dilamAmt > 0) {
        smsBuf.writeln('দিলাম: ${PartnerFinanceService.formatTaka(dilamAmt)}');
      }
      if (pelamAmt > 0) {
        smsBuf.writeln('পেলাম: ${PartnerFinanceService.formatTaka(pelamAmt)}');
      }
      smsBuf.writeln('$currLabel: ${PartnerFinanceService.formatTaka(currentDue.abs())}');
      if (voucherNote.isNotEmpty) {
        smsBuf.writeln('বিবরণ: $voucherNote');
      }
      try {
        await SharePlus.instance.share(
          ShareParams(
            text: smsBuf.toString(),
            subject: 'লেনদেন SMS - ${widget.party.name}',
            files: (attachedPhoto != null && File(attachedPhoto).existsSync())
                ? [XFile(attachedPhoto)]
                : null,
          ),
        );
      } catch (_) {}
    }

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _PartyTransactionReceiptScreen(
          party: widget.party,
          isSupplier: _isSupplier,
          previousDue: previousDue,
          dilamAmt: dilamAmt,
          pelamAmt: pelamAmt,
          currentDue: currentDue,
          note: voucherNote,
          date: voucherDate,
          initials: _initials(widget.party.name),
          photoPath: attachedPhoto,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _openReportSheet() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PartyFullReportScreen(party: widget.party),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgCol = isDark ? const Color(0xFF0F172A) : Colors.white;
    final pillBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F3F6);
    final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final now = DateTime.now();
    final bounds = _resolveDateBounds(now);
    final allPartyTxs = PartnerFinanceService.transactionsForParty(widget.party);
    final filtered = allPartyTxs.where((t) {
      if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
      if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
      return true;
    }).toList();

    final rawDue = widget.party.dueBalance;
    final bool showsPabo = _isSupplier ? rawDue > 0 : rawDue >= 0;
    final absDue = rawDue.abs();
    final balTitle = '${showsPabo ? 'পাবো' : 'দেবো'} ${PartnerFinanceService.formatTaka(absDue)}';

    String ageLabel = '(নতুন হিসাব)';
    if (allPartyTxs.isNotEmpty) {
      final days = now.difference(allPartyTxs.first.timestamp).inDays;
      ageLabel = days <= 0 ? '(আজ)' : '(${PartnerFinanceService.toBn(days)} দিন আগে)';
    }

    final dilamVal = double.tryParse(_dilamCtrl.text.trim()) ?? 0;
    final pelamVal = double.tryParse(_pelamCtrl.text.trim()) ?? 0;
    final canConfirm = dilamVal > 0 || pelamVal > 0;

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        backgroundColor: bgCol,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: const Color(0xFFF39222),
              child: Text(
                _initials(widget.party.name),
                style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.party.name,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Icon(Icons.call_rounded, size: 12, color: mutedCol),
                      const SizedBox(width: 4),
                      Text(
                        widget.party.phone,
                        style: TextStyle(fontSize: 12, color: mutedCol, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (v) async {
              if (v == 'edit') {
                final updated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddMemberScreen(
                      initialType: widget.party.type,
                      existingParty: widget.party,
                    ),
                  ),
                );
                if (updated == true && mounted) setState(() {});
              } else if (v == 'sms') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('SMS পাঠানোর API এখনো আসেনি (API pending)')),
                );
              } else if (v == 'report') {
                _openReportSheet();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${widget.party.phone} নম্বরে কল সংযোগ করা হচ্ছে...')),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18, color: PartnerTheme.primaryBlue),
                    SizedBox(width: 8),
                    Text('এডিট করুন', style: TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'call',
                child: Row(
                  children: [
                    Icon(Icons.call_outlined, size: 18, color: PartnerTheme.brandOrange),
                    SizedBox(width: 8),
                    Text('কল করুন'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'sms',
                child: Row(
                  children: [
                    Icon(Icons.sms_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('তাগাদা SMS পাঠান'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.article_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('পূর্ণাঙ্গ রিপোর্ট'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Divider(height: 1, color: borderCol.withValues(alpha: 0.6)),

          // Balance Header Strip: পাবো ৳ ০ + রিপোর্ট Pill
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      balTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: absDue == 0
                            ? const Color(0xFFB91C1C)
                            : (showsPabo ? const Color(0xFFB91C1C) : const Color(0xFF047857)),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ageLabel,
                      style: TextStyle(fontSize: 11.5, color: mutedCol),
                    ),
                  ],
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _openReportSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.article_outlined, size: 15, color: isDark ? Colors.white : const Color(0xFF1E293B)),
                        const SizedBox(width: 5),
                        const Text('রিপোর্ট', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Dual Inputs: দিলাম/বেচা & পেলাম
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      color: bgCol,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderCol),
                    ),
                    child: TextField(
                      controller: _dilamCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        prefixText: '৳ ',
                        prefixStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
                        hintText: _isSupplier ? 'দিলাম' : 'দিলাম/বেচা',
                        hintStyle: TextStyle(fontSize: 14.5, color: mutedCol, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      color: bgCol,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderCol),
                    ),
                    child: TextField(
                      controller: _pelamCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        prefixText: '৳ ',
                        prefixStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
                        hintText: _isSupplier ? 'পেলাম/নিলাম' : 'পেলাম',
                        hintStyle: TextStyle(fontSize: 14.5, color: mutedCol, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Payment Method Selector: ক্যাশ | ব্যাংক | মোবাইল ব্যাংকিং
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (final m in const [
                      ('cash', 'ক্যাশ', Icons.payments_outlined),
                      ('bank', 'ব্যাংক', Icons.account_balance_outlined),
                      ('mfs', 'মোবাইল ব্যাংকিং', Icons.phone_android_rounded),
                    ]) ...[
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
                            if (m.$1 == 'cash') {
                              setState(() {
                                _paymentMethod = 'cash';
                                _selectedAccount = null;
                              });
                              return;
                            }
                            setState(() => _paymentMethod = m.$1);
                            final picked = await showPaymentAccountPicker(
                              context: context,
                              providerType: m.$1,
                              currentSelection: _selectedAccount?.type == m.$1
                                  ? _selectedAccount
                                  : null,
                            );
                            if (picked != null && mounted) {
                              setState(() => _selectedAccount = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _paymentMethod == m.$1
                                  ? PartnerTheme.primaryBlue
                                  : bgCol,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _paymentMethod == m.$1
                                    ? PartnerTheme.primaryBlue
                                    : borderCol,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  m.$3,
                                  size: 14,
                                  color: _paymentMethod == m.$1
                                      ? Colors.white
                                      : PartnerTheme.primaryBlue,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    m.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: _paymentMethod == m.$1
                                          ? Colors.white
                                          : null,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (m.$1 != 'mfs') const SizedBox(width: 6),
                    ],
                  ],
                ),
                if (_paymentMethod != 'cash') ...[
                  const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final picked = await showPaymentAccountPicker(
                        context: context,
                        providerType: _paymentMethod,
                        currentSelection: _selectedAccount,
                      );
                      if (picked != null && mounted) {
                        setState(() => _selectedAccount = picked);
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              PartnerTheme.primaryBlue.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _paymentMethod == 'bank'
                                ? Icons.account_balance_outlined
                                : Icons.phone_android_rounded,
                            size: 15,
                            color: PartnerTheme.primaryBlue,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _selectedAccount != null &&
                                      _selectedAccount!.type == _paymentMethod
                                  ? '${_selectedAccount!.name} (${PartnerFinanceService.formatTaka(_selectedAccount!.balance)})'
                                  : (_paymentMethod == 'bank'
                                      ? 'ব্যাংক অ্যাকাউন্ট নির্বাচন করুন'
                                      : 'মোবাইল ব্যাংকিং অ্যাকাউন্ট নির্বাচন করুন'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PartnerTheme.primaryBlue,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Full-Width Description Input (বিবরণ)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              decoration: BoxDecoration(
                color: bgCol,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderCol),
              ),
              child: TextField(
                controller: _noteCtrl,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  icon: Icon(Icons.edit_note_outlined, size: 22, color: isDark ? Colors.white70 : Colors.black87),
                  hintText: 'বিবরণ',
                  hintStyle: TextStyle(fontSize: 15, color: mutedCol),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3 Action Pills Row: Date, SMS Switch, Photo
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _pickEntryDate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calendar_today_outlined, size: 14, color: mutedCol),
                        const SizedBox(width: 5),
                        Text(_shortBnDate(_selectedDate), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _sendTallyMessage = !_sendTallyMessage),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(11, 4, 6, 4),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('SMS-মেসেজ', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 6),
                        SizedBox(
                          height: 24,
                          child: FittedBox(
                            child: Switch(
                              value: _sendTallyMessage,
                              activeTrackColor: const Color(0xFF16A34A),
                              onChanged: (v) => setState(() => _sendTallyMessage = v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _pickReceiptPhoto,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    decoration: BoxDecoration(
                      color: _hasPhotoReceipt ? const Color(0xFFDCFCE7) : pillBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_a_photo_outlined,
                          size: 14,
                          color: _hasPhotoReceipt ? const Color(0xFF15803D) : mutedCol,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _hasPhotoReceipt ? 'ছবি ✓' : 'ছবি',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _hasPhotoReceipt ? const Color(0xFF15803D) : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_photoPath != null && File(_photoPath!).existsSync()) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        File(_photoPath!),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'রশিদ / ছবি সংযুক্ত আছে',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      tooltip: 'ছবি সরান',
                      onPressed: () => setState(() {
                        _photoPath = null;
                        _hasPhotoReceipt = false;
                      }),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Isolated Party Ledger Feed — Hidden by default, shown only after tapping রিপোর্ট
          Expanded(
            child: !_showHistory
                ? Center(
                    child: TextButton.icon(
                      onPressed: _openReportSheet,
                      icon: Icon(Icons.assessment_outlined, size: 18, color: mutedCol),
                      label: Text(
                        'হিস্ট্রি দেখতে উপরের রিপোর্টে ট্যাপ করুন',
                        style: TextStyle(fontSize: 12, color: mutedCol, fontWeight: FontWeight.w600),
                      ),
                    ),
                  )
                : filtered.isEmpty
                    ? Center(
                        child: Text('এই ফিল্টারে কোনো লেনদেন নেই', style: TextStyle(fontSize: 12.5, color: mutedCol)),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => Divider(height: 1, color: borderCol.withValues(alpha: 0.45)),
                        itemBuilder: (_, i) {
                          final t = filtered[i];
                          final isDilamSide = _isSupplier
                              ? t.customerName.contains('পরিশোধ')
                              : t.type == TransactionType.dueOut;
                          final col = isDilamSide ? const Color(0xFFB91C1C) : const Color(0xFF047857);
                          final badge = isDilamSide
                              ? (_isSupplier ? 'দিলাম' : 'দিলাম/বেচা')
                              : (_isSupplier ? 'পেলাম/ক্রয়' : 'পেলাম');
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.note,
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${PartnerFinanceService.formatBnDateTime(t.timestamp)} • $badge',
                                        style: TextStyle(fontSize: 10.5, color: mutedCol),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  PartnerFinanceService.formatTaka(t.amount),
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: col),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),

          // Pinned Bottom Pill Button: নিশ্চিত
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            color: bgCol,
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: canConfirm ? _submitEntry : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PartnerTheme.primaryBlue,
                    disabledBackgroundColor: PartnerTheme.primaryBlue.withValues(alpha: 0.35),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                  child: const Text(
                    'নিশ্চিত',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FULL-PAGE PARTY REPORT SCREEN (Search + Date Stepper + Filters at TOP)
// ─────────────────────────────────────────────────────────────────────────────
class PartyFullReportScreen extends StatefulWidget {
  final BusinessParty party;

  const PartyFullReportScreen({super.key, required this.party});

  @override
  State<PartyFullReportScreen> createState() => _PartyFullReportScreenState();
}

class _PartyFullReportScreenState extends State<PartyFullReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _periodMode = 'month'; // day, month, year, custom
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  String _typeFilter = 'all'; // all, dilam, pelam

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  bool get _isSupplier => widget.party.type == 'supplier';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _bn2(int n) => PartnerFinanceService.toBn(n).padLeft(2, '০');

  String _fmtBnDayMonthYear(DateTime d) =>
      '${_bn2(d.day)} ${_bnMonths[d.month - 1]}, ${PartnerFinanceService.toBn(d.year % 100)}';

  String get _rangeHeaderText {
    switch (_periodMode) {
      case 'day':
        return _fmtBnDayMonthYear(_anchor);
      case 'month':
        final first = DateTime(_anchor.year, _anchor.month, 1);
        final last = DateTime(_anchor.year, _anchor.month + 1, 0);
        return '${_fmtBnDayMonthYear(first)} - ${_fmtBnDayMonthYear(last)}';
      case 'year':
        return 'জানুয়ারি - ডিসেম্বর, ${PartnerFinanceService.toBn(_anchor.year)}';
      case 'custom':
        if (_customRange == null) return 'কাস্টম তারিখ';
        return '${_fmtBnDayMonthYear(_customRange!.start)} - ${_fmtBnDayMonthYear(_customRange!.end)}';
      default:
        return 'সব সময়';
    }
  }

  ({DateTime? start, DateTime? end}) _resolveDateBounds() {
    switch (_periodMode) {
      case 'day':
        final s = DateTime(_anchor.year, _anchor.month, _anchor.day);
        return (start: s, end: DateTime(s.year, s.month, s.day, 23, 59, 59, 999));
      case 'month':
        final s = DateTime(_anchor.year, _anchor.month, 1);
        final last = DateTime(_anchor.year, _anchor.month + 1, 0);
        return (start: s, end: DateTime(last.year, last.month, last.day, 23, 59, 59, 999));
      case 'year':
        return (
          start: DateTime(_anchor.year, 1, 1),
          end: DateTime(_anchor.year, 12, 31, 23, 59, 59, 999),
        );
      case 'custom':
        if (_customRange != null) {
          final s = DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day);
          final e = DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day, 23, 59, 59, 999);
          return (start: s, end: e);
        }
        return (start: null, end: null);
      default:
        return (start: null, end: null);
    }
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'তারিখ নির্বাচন করুন',
      confirmText: 'প্রয়োগ করুন',
      cancelText: 'বাতিল',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _periodMode = 'custom';
      });
    }
  }

  bool _isDilamTx(LedgerTransaction t) =>
      _isSupplier ? t.customerName.contains('পরিশোধ') : t.type == TransactionType.dueOut;

  Future<void> _export(
    List<LedgerTransaction> list,
    double totPelam,
    double totDilam, {
    required bool isExcel,
  }) async {
    try {
      await ReportExport.shareTransactions(
        isExcel: isExcel,
        title: '${widget.party.name} — পূর্ণাঙ্গ রিপোর্ট ($_rangeHeaderText)',
        subtitle: 'মোবাইল: ${widget.party.phone} • মোট এন্ট্রি: ${list.length}টি',
        list: list,
        totalIn: totPelam,
        totalOut: totDilam,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('রিপোর্ট তৈরি করা যায়নি: $e'),
          backgroundColor: PartnerTheme.brandOrange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final bounds = _resolveDateBounds();
    final q = _searchQuery.toLowerCase();
    final all = PartnerFinanceService.transactionsForParty(widget.party);

    final dateFiltered = all.where((t) {
      if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
      if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
      return true;
    }).toList();

    final filtered = dateFiltered.where((t) {
      final dilam = _isDilamTx(t);
      if (_typeFilter == 'dilam' && !dilam) return false;
      if (_typeFilter == 'pelam' && dilam) return false;
      if (q.isNotEmpty) {
        final hit = t.id.toLowerCase().contains(q) ||
            t.note.toLowerCase().contains(q) ||
            t.customerName.toLowerCase().contains(q) ||
            t.amount.toString().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final totDilam = filtered.where(_isDilamTx).fold(0.0, (s, t) => s + t.amount);
    final totPelam = filtered.where((t) => !_isDilamTx(t)).fold(0.0, (s, t) => s + t.amount);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.party.name} — রিপোর্ট',
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
            ),
            if (widget.party.phone.isNotEmpty)
              Text(
                widget.party.phone,
                style: TextStyle(fontSize: 11, color: mutedCol, fontWeight: FontWeight.w500),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.brandOrange),
            onPressed: () => _export(filtered, totPelam, totDilam, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryBlue),
            onPressed: () => _export(filtered, totPelam, totDilam, isExcel: true),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── TOP: 4 Tabs + Search + Type Filter ────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final (key, label) in const [
                      ('day', 'দিন'),
                      ('month', 'মাস'),
                      ('year', 'বছর'),
                      ('custom', 'কাস্টম'),
                    ]) ...[
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            if (key == 'custom') {
                              _pickCustomDateRange();
                            } else {
                              setState(() {
                                _periodMode = key;
                                _anchor = DateTime.now();
                              });
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                            decoration: BoxDecoration(
                              color: _periodMode == key ? PartnerTheme.primaryBlue : cardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _periodMode == key ? PartnerTheme.primaryBlue : borderCol,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (key == 'custom') ...[
                                  Icon(
                                    Icons.calendar_month_rounded,
                                    size: 12,
                                    color: _periodMode == key ? Colors.white : PartnerTheme.brandOrange,
                                  ),
                                  const SizedBox(width: 2),
                                ],
                                Flexible(
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _periodMode == key ? Colors.white : null,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (key != 'custom') const SizedBox(width: 6),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'আইডি, বিবরণ বা টাকা খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                          prefixIcon: const Icon(Icons.search_rounded, size: 19, color: PartnerTheme.primaryBlue),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                          filled: true,
                          fillColor: cardBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      tooltip: 'লেনদেনের ধরণ ফিল্টার',
                      onSelected: (v) => setState(() => _typeFilter = v),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'all', child: Text('সব লেনদেন')),
                        PopupMenuItem(
                          value: 'dilam',
                          child: Text(_isSupplier ? 'শুধু দিলাম/পরিশোধ' : 'শুধু দিলাম/বেচা'),
                        ),
                        PopupMenuItem(
                          value: 'pelam',
                          child: Text(_isSupplier ? 'শুধু পেলাম/ক্রয়' : 'শুধু পেলাম/আদায়'),
                        ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: _typeFilter == 'all'
                              ? cardBg
                              : PartnerTheme.brandOrange.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _typeFilter == 'all' ? borderCol : PartnerTheme.brandOrange,
                          ),
                        ),
                        child: Icon(
                          Icons.filter_list_rounded,
                          size: 20,
                          color: _typeFilter == 'all' ? PartnerTheme.primaryBlue : PartnerTheme.brandOrange,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Summary Strip (মোট দিলাম / মোট পেলাম) ────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: PartnerTheme.brandOrange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PartnerTheme.brandOrange.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isSupplier ? 'মোট দিলাম/পরিশোধ' : 'মোট দিলাম/বেচা',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PartnerTheme.brandOrange),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          PartnerFinanceService.formatTaka(totDilam),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: PartnerTheme.brandOrange),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PartnerTheme.primaryBlue.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isSupplier ? 'মোট পেলাম/ক্রয়' : 'মোট পেলাম/আদায়',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          PartnerFinanceService.formatTaka(totPelam),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Full Transaction List ─────────────────────────────────────────
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.receipt_long_outlined, size: 42, color: mutedCol.withValues(alpha: 0.5)),
                        const SizedBox(height: 8),
                        Text(
                          'এই সময়কালে কোনো লেনদেন পাওয়া যায়নি',
                          style: TextStyle(fontSize: 13, color: mutedCol, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final t = filtered[i];
                      final isDilam = _isDilamTx(t);
                      final accent = isDilam ? PartnerTheme.brandOrange : PartnerTheme.primaryBlue;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isDilam ? Icons.north_east_rounded : Icons.south_west_rounded,
                                size: 18,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.note.isEmpty ? t.customerName : t.note,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'ID: ${t.id}',
                                    style: TextStyle(fontSize: 10.5, color: mutedCol, fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    PartnerFinanceService.formatBnDateTime(t.timestamp),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: PartnerTheme.primaryBlue,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  PartnerFinanceService.formatTaka(t.amount),
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                                Text(
                                  isDilam ? 'দিলাম' : 'পেলাম',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FULL-SCREEN TRANSACTION RECEIPT (লেনদেনটি রেকর্ড করা হয়েছে।)
// Works for both দেনা (Supplier) & পাওনা (Customer), দিলাম & পেলাম
// ─────────────────────────────────────────────────────────────────────────────
class _PartyTransactionReceiptScreen extends StatelessWidget {
  final BusinessParty party;
  final bool isSupplier;
  final double previousDue;
  final double dilamAmt;
  final double pelamAmt;
  final double currentDue;
  final String note;
  final DateTime date;
  final String initials;
  final String? photoPath;

  const _PartyTransactionReceiptScreen({
    required this.party,
    required this.isSupplier,
    required this.previousDue,
    required this.dilamAmt,
    required this.pelamAmt,
    required this.currentDue,
    required this.note,
    required this.date,
    required this.initials,
    this.photoPath,
  });

  String _fmtBnAmount(double value) {
    final fixed = value.abs().toStringAsFixed(2);
    const en = '0123456789';
    const bn = '০১২৩৪৫৬৭৮৯';
    final buf = StringBuffer();
    for (final ch in fixed.split('')) {
      final idx = en.indexOf(ch);
      buf.write(idx == -1 ? ch : bn[idx]);
    }
    return buf.toString();
  }

  String _buildShareMessage({
    required String prevLabel,
    required String currLabel,
    required String voucherId,
  }) {
    final dateStr = PartnerFinanceService.formatBnDateTime(date);
    final b = StringBuffer()
      ..writeln('লেনদেনটি রেকর্ড করা হয়েছে।')
      ..writeln('ভাউচার আইডি: $voucherId')
      ..writeln('তারিখ: $dateStr')
      ..writeln('${party.name}${party.phone.isNotEmpty ? ' (${party.phone})' : ''}')
      ..writeln('--------------------')
      ..writeln('$prevLabel: ৳${_fmtBnAmount(previousDue)}')
      ..writeln('দিলাম: ৳${_fmtBnAmount(dilamAmt)}')
      ..writeln('পেলাম: ৳${_fmtBnAmount(pelamAmt)}')
      ..writeln('--------------------')
      ..writeln('$currLabel: ৳${_fmtBnAmount(currentDue)}');
    if (note.isNotEmpty) {
      b.writeln('বিবরণ: $note');
    }
    return b.toString();
  }

  Future<void> _shareText(String text, String subject) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
        files: (photoPath != null && File(photoPath!).existsSync())
            ? [XFile(photoPath!)]
            : null,
      ),
    );
  }

  Future<void> _sharePdf(
    BuildContext context, {
    required String prevLabel,
    required String currLabel,
    required String voucherId,
  }) async {
    try {
      await ReportExport.sharePdf(
        title: 'লেনদেন রসিদ ($voucherId)',
        subtitle: '${party.name} • ${PartnerFinanceService.formatBnDateTime(date)}',
        headers: ['বিবরণ', 'টাকা'],
        rows: [
          [prevLabel, '৳ ${_fmtBnAmount(previousDue)}'],
          ['দিলাম', '৳ ${_fmtBnAmount(dilamAmt)}'],
          ['পেলাম', '৳ ${_fmtBnAmount(pelamAmt)}'],
          [currLabel, '৳ ${_fmtBnAmount(currentDue)}'],
          if (note.isNotEmpty) ['নোট', note],
        ],
        filePrefix: 'receipt-$voucherId',
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('রসিদ তৈরি করা যায়নি: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgCol = isDark ? const Color(0xFF0F172A) : Colors.white;
    final outerCardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6);
    final innerCardBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final dividerCol = isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB);

    final bool prevShowsPabo = isSupplier ? previousDue > 0 : previousDue >= 0;
    final bool currShowsPabo = isSupplier ? currentDue > 0 : currentDue >= 0;
    final String prevLabel = prevShowsPabo ? 'পূর্বের পাবো' : 'পূর্বের দেবো';
    final String currLabel = currShowsPabo ? 'বর্তমান পাবো' : 'বর্তমান দেবো';
    final voucherId = 'VCH-${date.millisecondsSinceEpoch.toString().substring(7)}';
    final shareText = _buildShareMessage(
      prevLabel: prevLabel,
      currLabel: currLabel,
      voucherId: voucherId,
    );

    const greenCol = Color(0xFF0F9D58);
    const redCol = Color(0xFFC62828);

    return Scaffold(
      backgroundColor: bgCol,
      body: SafeArea(
        child: Column(
          children: [
            // Top-right close button
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 16, 4),
                child: InkWell(
                  onTap: () => Navigator.pop(context),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                ),
              ),
            ),

            const Spacer(flex: 1),

            // Receipt Card with overlapping green checkmark circle
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 30),
                    padding: const EdgeInsets.fromLTRB(16, 44, 16, 18),
                    decoration: BoxDecoration(
                      color: outerCardBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'লেনদেনটি রেকর্ড করা হয়েছে।',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: innerCardBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              // Party header
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: const Color(0xFFF39222),
                                    child: Text(
                                      initials,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          party.name,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (party.phone.isNotEmpty)
                                          Text(
                                            party.phone,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade600,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Divider(height: 24, color: dividerCol),
                              _receiptRow(
                                prevLabel,
                                _fmtBnAmount(previousDue),
                                valueColor: greenCol,
                              ),
                              const SizedBox(height: 12),
                              _receiptRow(
                                'দিলাম',
                                _fmtBnAmount(dilamAmt),
                                valueColor: redCol,
                              ),
                              const SizedBox(height: 12),
                              _receiptRow(
                                'পেলাম',
                                _fmtBnAmount(pelamAmt),
                                valueColor: greenCol,
                              ),
                              Divider(height: 24, color: dividerCol),
                              _receiptRow(
                                currLabel,
                                _fmtBnAmount(currentDue),
                                valueColor: greenCol,
                                isBold: true,
                              ),
                              if (note.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'বিবরণ: $note',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                              ],
                              if (photoPath != null && File(photoPath!).existsSync()) ...[
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(photoPath!),
                                    height: 110,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Overlapping green check circle
                  Positioned(
                    top: 0,
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: greenCol,
                        shape: BoxShape.circle,
                        border: Border.all(color: bgCol, width: 4),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(flex: 2),

            // Bottom Share Section: লেনদেন রেকর্ড শেয়ার করি
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(child: Divider(color: dividerCol)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'লেনদেন রেকর্ড শেয়ার করি',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: dividerCol)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _shareAction(
                    icon: Icons.picture_as_pdf_rounded,
                    color: const Color(0xFFB91C1C),
                    label: 'টালি-মেসেজ',
                    onTap: () => _sharePdf(
                      context,
                      prevLabel: prevLabel,
                      currLabel: currLabel,
                      voucherId: voucherId,
                    ),
                  ),
                  _shareAction(
                    icon: Icons.sms_rounded,
                    color: const Color(0xFFF59E0B),
                    label: 'এসএমএস',
                    onTap: () => _shareText(shareText, 'লেনদেন রসিদ - ${party.name}'),
                  ),
                  _shareAction(
                    icon: Icons.chat_rounded,
                    color: const Color(0xFF25D366),
                    label: 'হোয়াটসঅ্যাপ',
                    onTap: () => _shareText(shareText, 'লেনদেন রসিদ - ${party.name}'),
                  ),
                  _shareAction(
                    icon: Icons.bolt_rounded,
                    color: const Color(0xFF6366F1),
                    label: 'মেসেঞ্জার',
                    onTap: () => _shareText(shareText, 'লেনদেন রসিদ - ${party.name}'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _receiptRow(
    String label,
    String amount, {
    required Color valueColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            fontSize: 16,
            fontWeight: isBold ? FontWeight.w600 : FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _shareAction({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
