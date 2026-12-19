import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';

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
  bool _sendTallyMessage = false;
  bool _hasPhotoReceipt = false;
  bool _showHistory = false; // Hidden by default for clean UI; revealed on tapping রিপোর্ট
  String _datePreset = 'all'; // all, today, yesterday, week, month, custom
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
          accountType: 'cash',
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
          accountType: 'cash',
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
    _dilamCtrl.clear();
    _pelamCtrl.clear();
    _noteCtrl.clear();
    setState(() => _hasPhotoReceipt = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${widget.party.name}-এর হিসাব নিশ্চিত হয়েছে!'),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  void _openReportSheet() {
    setState(() => _showHistory = true);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final now = DateTime.now();
          final bounds = _resolveDateBounds(now);
          final all = PartnerFinanceService.transactionsForParty(widget.party);
          final filtered = all.where((t) {
            if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
            if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
            return true;
          }).toList();

          final totDilam = filtered
              .where((t) => _isSupplier ? t.customerName.contains('পরিশোধ') : t.type == TransactionType.dueOut)
              .fold(0.0, (s, t) => s + t.amount);
          final totPelam = filtered
              .where((t) => _isSupplier ? !t.customerName.contains('পরিশোধ') : t.type == TransactionType.cashIn)
              .fold(0.0, (s, t) => s + t.amount);

          Widget filterBtn(String key, String label) {
            final sel = _datePreset == key;
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : null)),
                selected: sel,
                selectedColor: const Color(0xFFD81B4C),
                onSelected: (_) {
                  setState(() => _datePreset = key);
                  setModalState(() {});
                },
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${widget.party.name} — পূর্ণাঙ্গ রিপোর্ট', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      filterBtn('all', 'সব তারিখ'),
                      filterBtn('today', 'আজ'),
                      filterBtn('yesterday', 'গতকাল'),
                      filterBtn('week', 'গত ৭ দিন'),
                      filterBtn('month', 'এই মাস'),
                      ActionChip(
                        avatar: const Icon(Icons.date_range_rounded, size: 14),
                        label: const Text('তারিখ বাছুন', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        onPressed: () async {
                          final picked = await showDateRangePicker(
                            context: ctx,
                            firstDate: DateTime(now.year - 2),
                            lastDate: now,
                          );
                          if (picked != null) {
                            setState(() {
                              _customRange = picked;
                              _datePreset = 'custom';
                            });
                            setModalState(() {});
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_isSupplier ? 'মোট দিলাম/পরিশোধ' : 'মোট দিলাম/বেচা', style: const TextStyle(fontSize: 11, color: Color(0xFF991B1B))),
                            const SizedBox(height: 3),
                            Text(PartnerFinanceService.formatTaka(totDilam), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFB91C1C))),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_isSupplier ? 'মোট পেলাম/ক্রয়' : 'মোট পেলাম/আদায়', style: const TextStyle(fontSize: 11, color: Color(0xFF065F46))),
                            const SizedBox(height: 3),
                            Text(PartnerFinanceService.formatTaka(totPelam), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF047857))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      try {
                        await ReportExport.shareTransactions(
                          isExcel: false,
                          title: '${widget.party.name} — পূর্ণাঙ্গ রিপোর্ট',
                          subtitle: 'মোট এন্ট্রি: ${filtered.length}টি',
                          list: filtered,
                          totalIn: totPelam,
                          totalOut: totDilam,
                        );
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('PDF তৈরি করা যায়নি: $e'),
                          backgroundColor: PartnerTheme.dangerRose));
                      }
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('রিপোর্ট শেয়ার / PDF'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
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
                style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.party.name,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
            onSelected: (v) {
              if (v == 'sms') {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('SMS পাঠানোর API এখনো আসেনি (API pending)')),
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
              PopupMenuItem(value: 'call', child: Text('কল করুন')),
              PopupMenuItem(value: 'sms', child: Text('তাগাদা SMS পাঠান')),
              PopupMenuItem(value: 'report', child: Text('পূর্ণাঙ্গ রিপোর্ট')),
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
                        fontWeight: FontWeight.w800,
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
                        prefixStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87),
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
                        prefixStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87),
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
                  onTap: () {
                    setState(() => _hasPhotoReceipt = !_hasPhotoReceipt);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(_hasPhotoReceipt ? 'রসিদ/পণ্যের ছবি সংযুক্ত হয়েছে!' : 'ছবি সরানো হয়েছে'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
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
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: col),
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
                    backgroundColor: const Color(0xFFD81B4C),
                    disabledBackgroundColor: const Color(0xFFF3D5DA),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                  child: const Text(
                    'নিশ্চিত',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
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
