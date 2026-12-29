import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

@Preview(name: 'Cash Closing Screen', size: Size(390, 844))
Widget cashClosingPreview() {
  return const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: CashClosingScreen(),
  );
}

class CashClosingScreen extends StatefulWidget {
  const CashClosingScreen({super.key});

  @override
  State<CashClosingScreen> createState() => _CashClosingScreenState();
}

class _CashClosingScreenState extends State<CashClosingScreen> {
  final TextEditingController _countedCtrl = TextEditingController();
  final TextEditingController _drawingsCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  bool _showDenomCounter = false;
  bool _submitting = false;

  final Map<int, int> _notesCount = {
    1000: 0,
    500: 0,
    200: 0,
    100: 0,
    50: 0,
    20: 0,
    10: 0,
  };
  late final Map<int, TextEditingController> _noteCtrls;

  @override
  void initState() {
    super.initState();
    _noteCtrls = {for (final d in _notesCount.keys) d: TextEditingController()};
    final cashBal = PartnerFinanceService.cashBalance;
    if (cashBal > 0) {
      _countedCtrl.text = cashBal.toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    _countedCtrl.dispose();
    _drawingsCtrl.dispose();
    _noteCtrl.dispose();
    for (final c in _noteCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _counted => double.tryParse(_countedCtrl.text.trim()) ?? 0;
  double get _drawings => double.tryParse(_drawingsCtrl.text.trim()) ?? 0;

  void _syncFromDenominations() {
    var total = 0;
    _notesCount.forEach((denom, count) {
      total += denom * count;
    });
    _countedCtrl.text = total.toString();
    setState(() {});
  }

  void _setDenomCount(int denom, int nextCount, {bool syncTextCtrl = true}) {
    final safe = nextCount < 0 ? 0 : nextCount;
    _notesCount[denom] = safe;
    if (syncTextCtrl) {
      final ctrl = _noteCtrls[denom];
      if (ctrl != null) {
        ctrl.text = safe == 0 ? '' : safe.toString();
      }
    }
    _syncFromDenominations();
  }

  void _addToField(TextEditingController ctrl, double add) {
    final cur = double.tryParse(ctrl.text.trim()) ?? 0;
    final next = (cur + add).clamp(0.0, 99999999.0);
    ctrl.text = next == 0 ? '' : next.toStringAsFixed(0);
    setState(() {});
  }

  Future<void> _submitClosing() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final diff = await PartnerFinanceService.reconcileCashBox(
      countedCash: _counted,
      ownerDrawings: _drawings,
      note: _noteCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (diff == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('দৈনিক ক্যাশবক্স মিলাই ও ক্লোজিং সম্পন্ন হয়েছে!'),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
    Navigator.pop(context, true);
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

    final expected = PartnerFinanceService.cashBalance;
    final now0 = DateTime.now();
    final cashTx = PartnerFinanceService.transactions
        .where(
          (t) =>
              t.accountType == 'cash' &&
              t.timestamp.year == now0.year &&
              t.timestamp.month == now0.month &&
              t.timestamp.day == now0.day,
        )
        .toList();
    final todayIn = cashTx
        .where((t) => t.type == TransactionType.cashIn)
        .fold(0.0, (s, t) => s + t.amount);
    final todayOut = cashTx
        .where((t) => t.type != TransactionType.cashIn)
        .fold(0.0, (s, t) => s + t.amount);

    final accountedTotal = _counted + _drawings;
    final diff = accountedTotal - expected;
    final now = DateTime.now();
    final dateStr =
        '${PartnerFinanceService.toBn(now.day).padLeft(2, '০')}/${PartnerFinanceService.toBn(now.month).padLeft(2, '০')}/${PartnerFinanceService.toBn(now.year)}';

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: const Text(
          'ক্যাশবক্স মিলাই (দৈনিক ক্লোজিং)',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 13,
                  color: Color(0xFF1D4ED8),
                ),
                const SizedBox(width: 5),
                Text(
                  dateStr,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Categorized Khata Summary Card
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: PartnerTheme.primaryBlue.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.menu_book_rounded,
                                    size: 16,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'খাতার হিসাব সারসংক্ষেপ',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              PartnerFinanceService.formatTaka(expected),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _miniStatPill(
                                label: 'নগদ জমা (+)',
                                value: PartnerFinanceService.formatTaka(
                                  todayIn,
                                ),
                                color: PartnerTheme.primaryEmerald,
                                bgColor: PartnerTheme.primaryEmerald.withValues(
                                  alpha: 0.08,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _miniStatPill(
                                label: 'নগদ খরচ (-)',
                                value: PartnerFinanceService.formatTaka(
                                  todayOut,
                                ),
                                color: PartnerTheme.dangerRose,
                                bgColor: PartnerTheme.dangerRose.withValues(
                                  alpha: 0.08,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Category: Cash in Box (সহজ এন্ট্রি + ঐচ্ছিক নোট গণনা)
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: PartnerTheme.primaryEmerald
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.point_of_sale_rounded,
                                    size: 16,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'ক্যাশবক্সে কত আছে',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      ' *',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: PartnerTheme.dangerRose,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(
                                () => _showDenomCounter = !_showDenomCounter,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: _showDenomCounter
                                      ? PartnerTheme.primaryEmerald
                                      : const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  _showDenomCounter
                                      ? 'নোট গণনা বন্ধ'
                                      : 'নোট গণনা করুন',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _showDenomCounter
                                        ? Colors.white
                                        : const Color(0xFF047857),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          height: 64,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TextField(
                            controller: _countedCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textAlign: TextAlign.center,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: '৳ ০',
                              hintStyle: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF94A3B8),
                              ),
                              prefixText: '৳ ',
                              prefixStyle: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            ActionChip(
                              label: Text(
                                'খাতার সমান (${PartnerFinanceService.formatTaka(expected)})',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              backgroundColor: const Color(0xFFEEF2FF),
                              side: BorderSide.none,
                              onPressed: () {
                                _countedCtrl.text = expected.toStringAsFixed(0);
                                setState(() {});
                              },
                            ),
                            ActionChip(
                              label: const Text(
                                '+৫০০',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              side: BorderSide(color: borderCol),
                              onPressed: () => _addToField(_countedCtrl, 500),
                            ),
                            ActionChip(
                              label: const Text(
                                '+১,০০০',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              side: BorderSide(color: borderCol),
                              onPressed: () => _addToField(_countedCtrl, 1000),
                            ),
                            ActionChip(
                              label: const Text(
                                'খালি করুন',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: PartnerTheme.dangerRose,
                                ),
                              ),
                              side: BorderSide(color: borderCol),
                              onPressed: () {
                                _countedCtrl.clear();
                                _notesCount.updateAll((_, _) => 0);
                                for (final c in _noteCtrls.values) {
                                  c.clear();
                                }
                                setState(() {});
                              },
                            ),
                          ],
                        ),
                        if (_showDenomCounter) ...[
                          const Divider(height: 20),
                          const Text(
                            'ব্যাংক নোট গণনা (সংখ্যা লিখুন বা +/- চাপুন)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ..._notesCount.entries.map((e) {
                            final denom = e.key;
                            final count = e.value;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 66,
                                    child: Text(
                                      '৳ ${PartnerFinanceService.toBn(denom)} ×',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: count > 0
                                        ? () => _setDenomCount(denom, count - 1)
                                        : null,
                                    icon: const Icon(
                                      Icons.remove_circle_outline_rounded,
                                      size: 20,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  SizedBox(
                                    width: 68,
                                    height: 36,
                                    child: TextField(
                                      controller: _noteCtrls[denom],
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      onChanged: (val) => _setDenomCount(
                                        denom,
                                        int.tryParse(val.trim()) ?? 0,
                                        syncTextCtrl: false,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: '০',
                                        hintStyle: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF94A3B8),
                                        ),
                                        filled: true,
                                        fillColor: fieldBg,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 4,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          borderSide: BorderSide(
                                            color: borderCol,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          borderSide: BorderSide(
                                            color: borderCol,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () =>
                                        _setDenomCount(denom, count + 1),
                                    icon: const Icon(
                                      Icons.add_circle_outline_rounded,
                                      size: 20,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  const Spacer(),
                                  Text(
                                    PartnerFinanceService.formatTaka(
                                      (denom * count).toDouble(),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: PartnerTheme.primaryEmerald,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3. Category: Owner Drawings (মালিক কত নিলো)
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: PartnerTheme.warningAmber.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.person_outline_rounded,
                                    size: 16,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'মালিক কত নিলো (উত্তোলন)',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const Text(
                              'ঐচ্ছিক',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          height: 60,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TextField(
                            controller: _drawingsCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textAlign: TextAlign.center,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: '৳ ০',
                              hintStyle: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF94A3B8),
                              ),
                              prefixText: '৳ ',
                              prefixStyle: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            ActionChip(
                              label: const Text(
                                'নেই (৳ ০)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              side: BorderSide(color: borderCol),
                              onPressed: () {
                                _drawingsCtrl.clear();
                                setState(() {});
                              },
                            ),
                            ActionChip(
                              label: const Text(
                                '+৫০০',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              side: BorderSide(color: borderCol),
                              onPressed: () => _addToField(_drawingsCtrl, 500),
                            ),
                            ActionChip(
                              label: const Text(
                                '+১,০০০',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              side: BorderSide(color: borderCol),
                              onPressed: () => _addToField(_drawingsCtrl, 1000),
                            ),
                            ActionChip(
                              label: const Text(
                                '+২,০০০',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              side: BorderSide(color: borderCol),
                              onPressed: () => _addToField(_drawingsCtrl, 2000),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. Live Tally & Notes Card
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'সমন্বয় ও গরমিল হিসাব',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Divider(height: 18),
                        _tallyRow(
                          'ক্যাশবক্সে আছে',
                          PartnerFinanceService.formatTaka(_counted),
                        ),
                        const SizedBox(height: 6),
                        _tallyRow(
                          'মালিক নিলো (+)',
                          PartnerFinanceService.formatTaka(_drawings),
                        ),
                        const SizedBox(height: 6),
                        _tallyRow(
                          'খাতার হিসাব (লক্ষ্য)',
                          PartnerFinanceService.formatTaka(expected),
                        ),
                        const Divider(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: diff == 0
                                ? PartnerTheme.primaryEmerald.withValues(
                                    alpha: 0.1,
                                  )
                                : diff > 0
                                ? PartnerTheme.primaryBlue.withValues(
                                    alpha: 0.1,
                                  )
                                : PartnerTheme.dangerRose.withValues(
                                    alpha: 0.1,
                                  ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                diff == 0
                                    ? Icons.check_circle_rounded
                                    : diff > 0
                                    ? Icons.trending_up_rounded
                                    : Icons.warning_amber_rounded,
                                size: 18,
                                color: diff == 0
                                    ? PartnerTheme.primaryEmerald
                                    : diff > 0
                                    ? PartnerTheme.primaryBlue
                                    : PartnerTheme.dangerRose,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  diff == 0
                                      ? 'হিসাব ১০০% মিলে গেছে! কোনো গরমিল নেই।'
                                      : diff > 0
                                      ? 'বাড়তি ${PartnerFinanceService.formatTaka(diff)} "ক্যাশ বেচা (সমন্বিত)" হিসেবে যুক্ত হবে।'
                                      : 'ঘাটতি ${PartnerFinanceService.formatTaka(diff.abs())} ক্যাশবক্স ঘাটতি হিসেবে সমন্বয় হবে।',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: diff == 0
                                        ? const Color(0xFF047857)
                                        : diff > 0
                                        ? PartnerTheme.primaryBlue
                                        : PartnerTheme.dangerRose,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: TextField(
                            controller: _noteCtrl,
                            style: const TextStyle(fontSize: 13),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              icon: Icon(
                                Icons.edit_note_rounded,
                                size: 20,
                                color: Color(0xFF64748B),
                              ),
                              hintText: 'ক্লোজিং নোট (ঐচ্ছিক)',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Pinned CTA
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(top: BorderSide(color: borderCol)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _submitClosing,
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 20,
                  ),
                  label: const Text(
                    'ক্যাশবক্স সমন্বয় সম্পন্ন করুন',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStatPill({
    required String label,
    required String value,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tallyRow(String label, String val) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          val,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

@Preview(name: 'Cash Closing Screen', size: Size(390, 844))
Widget cashClosingScreenPreview() {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PartnerTheme.lightTheme,
    home: const CashClosingScreen(),
  );
}
