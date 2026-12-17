import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

class VoiceQuickEntryScreen extends StatefulWidget {
  const VoiceQuickEntryScreen({super.key});

  @override
  State<VoiceQuickEntryScreen> createState() => _VoiceQuickEntryScreenState();
}

class _VoiceQuickEntryScreenState extends State<VoiceQuickEntryScreen> {
  final TextEditingController _voiceTextCtrl = TextEditingController();
  final TextEditingController _partyOrTitleCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final FocusNode _voiceFocus = FocusNode();

  bool _isListening = false;
  String _entryType = 'sale'; // 'sale' | 'expense' | 'collection' | 'credit'
  String _accountType = 'cash'; // 'cash' | 'mfs' | 'bank'

  static const List<Map<String, String>> _sampleCommands = [
    {'label': 'বিক্রি (নগদ)', 'cmd': 'রহিম ভাই ৫ কেজি চাল নগদ বিক্রি ৮৫০ টাকা'},
    {'label': 'দোকান খরচ', 'cmd': 'চা নাস্তা ও যাতায়াত খরচ ১২০ টাকা ক্যাশ'},
    {
      'label': 'বিকাশে পাওনা আদায়',
      'cmd': 'করিম স্টোর বাকি পরিশোধ ৫০০ টাকা বিকাশ',
    },
    {
      'label': 'ক্রেতার বাকি বিক্রি',
      'cmd': 'জহিরুল ইসলাম বাকি বিক্রি ১২০০ টাকা',
    },
  ];

  @override
  void dispose() {
    _voiceTextCtrl.dispose();
    _partyOrTitleCtrl.dispose();
    _amountCtrl.dispose();
    _voiceFocus.dispose();
    super.dispose();
  }

  String _bnToEnDigits(String input) {
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(bn[i], '$i');
    }
    return out;
  }

  void _parseCommand(String raw) {
    final txt = raw.trim();
    if (txt.isEmpty) {
      setState(() {});
      return;
    }

    final norm = _bnToEnDigits(txt);
    final amtMatch = RegExp(r'(\d+(?:\.\d+)?)').allMatches(norm).toList();
    double? parsedAmt;
    if (amtMatch.isNotEmpty) {
      // Prefer number next to টাকা or largest monetary value >= 10, else last number.
      for (final m in amtMatch.reversed) {
        final v = double.tryParse(m.group(1) ?? '');
        if (v != null && v > 0) {
          parsedAmt = v;
          break;
        }
      }
    }

    var detectedType = _entryType;
    if (txt.contains('খরচ') ||
        txt.contains('বিল') ||
        txt.contains('ভাড়া') ||
        txt.contains('নাস্তা') ||
        txt.contains('বেতন')) {
      detectedType = 'expense';
    } else if (txt.contains('আদায়') ||
        txt.contains('পরিশোধ') ||
        txt.contains('জমা')) {
      detectedType = 'collection';
    } else if (txt.contains('বাকি') &&
        !txt.contains('পরিশোধ') &&
        !txt.contains('আদায়')) {
      detectedType = 'credit';
    } else if (txt.contains('বিক্রি') ||
        txt.contains('বেচা') ||
        txt.contains('নগদ')) {
      detectedType = 'sale';
    }

    var detectedAcc = _accountType;
    if (txt.contains('বিকাশ') ||
        txt.contains('নগদ এপ') ||
        txt.contains('রকেট') ||
        txt.contains('bkash') ||
        txt.contains('nagad') ||
        txt.contains('mfs')) {
      detectedAcc = 'mfs';
    } else if (txt.contains('ব্যাংক') ||
        txt.contains('কার্ড') ||
        txt.contains('bank')) {
      detectedAcc = 'bank';
    } else {
      detectedAcc = 'cash';
    }

    // Extract clean descriptive party or title by removing common action filler words & numbers
    var cleanTitle = txt
        .replaceAll(RegExp(r'[0-9০-৯]+(?:\.[0-9০-৯]+)?'), '')
        .replaceAll(
          RegExp(
            r'(টাকায়|টাকা|নগদ|বিক্রি|বেচা|করলাম|খরচ|বিল|পরিশোধ|আদায়|বিকাশ|বিকাশে|ব্যাংক|ব্যাংকে|ক্যাশ|ক্যাশে|বাকি|দিয়েছে|নিয়েছে|জমা)',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleanTitle.isEmpty) {
      cleanTitle = detectedType == 'expense'
          ? 'দ্রুত দোকান খরচ'
          : detectedType == 'collection'
          ? 'পাওনা আদায়'
          : 'কুইক ভয়েস ক্রেতা';
    }

    setState(() {
      _entryType = detectedType;
      _accountType = detectedAcc;
      if (parsedAmt != null) {
        _amountCtrl.text = parsedAmt.toStringAsFixed(0);
      }
      _partyOrTitleCtrl.text = cleanTitle;
    });
  }

  void _toggleVoiceCapture() {
    setState(() => _isListening = !_isListening);
    if (_isListening) {
      _voiceFocus.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'অ্যাপে সরাসরি ভয়েস শোনার ব্যবস্থা নেই — কীবোর্ডের মাইক চেপে বলুন বা লিখুন',
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _saveQuickEntry() async {
    final amt = double.tryParse(_bnToEnDigits(_amountCtrl.text.trim())) ?? 0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সঠিক টাকার পরিমাণ লিখুন বা ভয়েস কমান্ড দিন'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }

    final title = _partyOrTitleCtrl.text.trim().isEmpty
        ? (_entryType == 'expense' ? 'দোকান খরচ' : 'দ্রুত এন্ট্রি')
        : _partyOrTitleCtrl.text.trim();

    bool ok = false;
    if (_entryType == 'sale') {
      // Amount-only quick sale -> real cashbook income entry.
      ok = await PartnerFinanceService.addAccountEntry(
        accountType: _accountType,
        title: '$title (বিক্রয়)',
        amount: amt,
        isDeposit: true,
        note: 'দ্রুত এন্ট্রি বিক্রি',
        category: 'পণ্য বিক্রয় (নগদ)',
      );
    } else if (_entryType == 'credit') {
      final matched = PartnerFinanceService.parties.where(
        (p) =>
            p.type == 'customer' &&
            (p.name.contains(title) || title.contains(p.name)),
      );
      if (matched.isEmpty) {
        ApiService.showNotice(
          'বাকির জন্য আগে সদস্য লিস্টে কাস্টমার যোগ করুন — কিছু সেভ হয়নি',
        );
        return;
      }
      ok = await PartnerFinanceService.recordPartyNewCredit(
        partyId: matched.first.id,
        amount: amt,
        isSupplierCredit: false,
        note: 'দ্রুত এন্ট্রি বাকি বিক্রি',
      );
    } else if (_entryType == 'collection') {
      final matchedParty = PartnerFinanceService.parties.where(
        (p) => p.name.contains(title) || title.contains(p.name),
      );
      if (matchedParty.isEmpty) {
        ApiService.showNotice(
          'এই নামে পার্টি পাওয়া যায়নি — বাকি আদায় সেভ হয়নি',
        );
        return;
      }
      ok = await PartnerFinanceService.recordDuePayment(
        partyId: matchedParty.first.id,
        amount: amt,
        isSupplierPayment: matchedParty.first.type == 'supplier',
        accountType: _accountType,
        note: 'দ্রুত এন্ট্রি আদায়',
      );
    } else {
      ok = await PartnerFinanceService.addExpense(
        title: title,
        amount: amt,
        accountType: _accountType,
        note: 'দ্রুত খরচ এন্ট্রি',
        category: title,
      );
    }

    if (!mounted || !ok) return;
    _voiceTextCtrl.clear();
    _partyOrTitleCtrl.clear();
    _amountCtrl.clear();
    setState(() => _isListening = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$title — ${PartnerFinanceService.formatTaka(amt)} দ্রুত সেভ হয়েছে!',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF3F6FA);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F4F8);
    final borderCol = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE5EAF0);

    final recentTx = PartnerFinanceService.transactions.take(5).toList();

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => Navigator.pop(context, true),
        ),
        titleSpacing: 0,
        title: const Text(
          'দ্রুত এন্ট্রি (কীবোর্ড মাইক/লেখা)',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Interactive Voice Command Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _toggleVoiceCapture,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: _isListening
                                ? PartnerTheme.dangerRose
                                : PartnerTheme.primaryBlue,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color:
                                    (_isListening
                                            ? PartnerTheme.dangerRose
                                            : PartnerTheme.primaryBlue)
                                        .withValues(alpha: 0.28),
                                blurRadius: _isListening ? 14 : 6,
                              ),
                            ],
                          ),
                          child: Icon(
                            _isListening
                                ? Icons.graphic_eq_rounded
                                : Icons.mic_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isListening ? 'কীবোর্ডের মাইকে বলুন বা লিখুন' : 'এক লাইনে লিখুন (কীবোর্ড মাইক ব্যবহার করা যাবে)',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'যেমন: "রহিম নগদ বিক্রি ৮৫০" বা "খরচ ১২০"',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: fieldBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: TextField(
                      controller: _voiceTextCtrl,
                      focusNode: _voiceFocus,
                      onChanged: _parseCommand,
                      maxLines: 2,
                      minLines: 1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'এক লাইনে লিখুন বা কীবোর্ড মাইকে বলুন...',
                        hintStyle: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _sampleCommands.map((s) {
                        return ActionChip(
                          label: Text(
                            s['label']!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          backgroundColor: const Color(0xFFEEF2FF),
                          side: BorderSide.none,
                          onPressed: () {
                            _voiceTextCtrl.text = s['cmd']!;
                            _parseCommand(s['cmd']!);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. Super-Fast Verified Entry Form
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'দ্রুত এন্ট্রি কনফার্ম করুন',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _typeChip(
                        'sale',
                        'নগদ বিক্রি',
                        PartnerTheme.primaryEmerald,
                      ),
                      _typeChip(
                        'credit',
                        'বাকি বিক্রি',
                        PartnerTheme.warningAmber,
                      ),
                      _typeChip(
                        'expense',
                        'দোকান খরচ',
                        PartnerTheme.dangerRose,
                      ),
                      _typeChip(
                        'collection',
                        'পাওনা আদায়',
                        PartnerTheme.primaryBlue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fieldBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: TextField(
                      controller: _amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: '৳ ০',
                        hintStyle: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF94A3B8),
                        ),
                        prefixText: '৳ ',
                        prefixStyle: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [50, 100, 500, 1000].map((v) {
                      return ActionChip(
                        label: Text(
                          '+$v',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        side: BorderSide(color: borderCol),
                        onPressed: () {
                          final cur =
                              double.tryParse(
                                _bnToEnDigits(_amountCtrl.text.trim()),
                              ) ??
                              0;
                          _amountCtrl.text = (cur + v).toStringAsFixed(0);
                          setState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: fieldBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      controller: _partyOrTitleCtrl,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        icon: Icon(
                          Icons.person_outline_rounded,
                          size: 19,
                          color: Color(0xFF64748B),
                        ),
                        hintText: 'ক্রেতার নাম বা খরচের বিবরণ',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _accPill('cash', 'ক্যাশ'),
                      const SizedBox(width: 8),
                      _accPill('mfs', 'বিকাশ / নগদ'),
                      const SizedBox(width: 8),
                      _accPill('bank', 'ব্যাংক'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _saveQuickEntry,
                      icon: const Icon(Icons.bolt_rounded, size: 20),
                      label: const Text(
                        'দ্রুত এন্ট্রি সেভ করুন',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D4ED8),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3. Recent Entries
            const Text(
              'সাম্প্রতিক দ্রুত এন্ট্রি ও লেনদেন',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ...recentTx.map((t) {
              final isIn = t.type == TransactionType.cashIn;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    backgroundColor:
                        (isIn
                                ? PartnerTheme.primaryEmerald
                                : PartnerTheme.dangerRose)
                            .withValues(alpha: 0.14),
                    child: Icon(
                      isIn
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      size: 16,
                      color: isIn
                          ? PartnerTheme.primaryEmerald
                          : PartnerTheme.dangerRose,
                    ),
                  ),
                  title: Text(
                    t.customerName,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    t.note,
                    style: const TextStyle(fontSize: 10.5),
                  ),
                  trailing: Text(
                    '${isIn ? '+' : '-'}${PartnerFinanceService.formatTaka(t.amount)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: isIn
                          ? PartnerTheme.primaryEmerald
                          : PartnerTheme.dangerRose,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _typeChip(String value, String label, Color color) {
    final selected = _entryType == value;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: selected ? Colors.white : null,
        ),
      ),
      selected: selected,
      selectedColor: color,
      onSelected: (_) => setState(() => _entryType = value),
    );
  }

  Widget _accPill(String value, String label) {
    final selected = _accountType == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _accountType = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFE0ECFF) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? const Color(0xFF1E3A8A) : Colors.transparent,
              width: 1.4,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: selected
                  ? const Color(0xFF1E3A8A)
                  : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
