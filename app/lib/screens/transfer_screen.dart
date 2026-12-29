import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/account_picker_sheet.dart';

class AddTransferScreen extends StatefulWidget {
  const AddTransferScreen({super.key});

  @override
  State<AddTransferScreen> createState() => _AddTransferScreenState();
}

class _AddTransferScreenState extends State<AddTransferScreen> {
  String _fromType = 'cash'; // cash, bank, mfs
  String _toType = 'bank'; // cash, bank, mfs
  String? _selectedFromAccId;
  String? _selectedToAccId;
  DateTime _selectedDate = DateTime.now();

  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _syncDefaultAccountIds();
  }

  void _syncDefaultAccountIds() {
    final fromList = PartnerFinanceService.accounts.where((a) => a.type == _fromType).toList();
    final toList = PartnerFinanceService.accounts.where((a) => a.type == _toType).toList();
    if (fromList.isNotEmpty && !fromList.any((a) => a.id == _selectedFromAccId)) {
      _selectedFromAccId = fromList.first.id;
    }
    if (toList.isNotEmpty && !toList.any((a) => a.id == _selectedToAccId)) {
      _selectedToAccId = toList.first.id;
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickSpecificAccount({required bool isFrom}) async {
    final targetType = isFrom ? _fromType : _toType;
    if (targetType == 'bank' || targetType == 'mfs') {
      final currentId = isFrom ? _selectedFromAccId : _selectedToAccId;
      final currentAcc = PartnerFinanceService.accounts
          .where((a) => a.id == currentId)
          .firstOrNull;
      final picked = await showPaymentAccountPicker(
        context: context,
        providerType: targetType,
        currentSelection: currentAcc,
      );
      if (picked != null && mounted) {
        setState(() {
          if (isFrom) {
            _selectedFromAccId = picked.id;
          } else {
            _selectedToAccId = picked.id;
          }
        });
      }
      return;
    }

    final list = PartnerFinanceService.accounts.where((a) => a.type == targetType).toList();
    if (list.isEmpty) return;

    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ক্যাশ অ্যাকাউন্ট নির্বাচন করুন',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const Divider(),
            ...list.map((a) => ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: const Icon(Icons.account_balance_wallet_outlined, color: PartnerTheme.primaryBlue),
              title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
              trailing: Text(PartnerFinanceService.formatTaka(a.balance), style: const TextStyle(fontWeight: FontWeight.w700, color: PartnerTheme.primaryBlue)),
              onTap: () {
                setState(() {
                  if (isFrom) {
                    _selectedFromAccId = a.id;
                  } else {
                    _selectedToAccId = a.id;
                  }
                });
                Navigator.pop(ctx);
              },
            )),
          ],
        ),
      ),
    );
  }

  Future<void> _submitTransfer() async {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final fromAcc = PartnerFinanceService.accounts.where((a) => a.id == _selectedFromAccId).firstOrNull;
    final toAcc = PartnerFinanceService.accounts.where((a) => a.id == _selectedToAccId).firstOrNull;

    if (amt <= 0 || fromAcc == null || toAcc == null || fromAcc.id == toAcc.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সঠিক পরিমাণ ও দুটি আলাদা অ্যাকাউন্ট নির্বাচন করুন!')),
      );
      return;
    }
    if (fromAcc.balance < amt) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${fromAcc.name}-এ পর্যাপ্ত ব্যালেন্স নেই!')),
      );
      return;
    }

    final ok = await PartnerFinanceService.transferFunds(
      fromAccId: fromAcc.id,
      toAccId: toAcc.id,
      amount: amt,
      note: _noteCtrl.text.trim(),
      timestamp: _selectedDate,
    );
    if (!mounted || !ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ট্রান্সফার সম্পন্ন হয়েছে!')),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final fieldBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF2F5F9);
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final fromAcc = PartnerFinanceService.accounts.where((a) => a.id == _selectedFromAccId).firstOrNull;
    final toAcc = PartnerFinanceService.accounts.where((a) => a.id == _selectedToAccId).firstOrNull;
    final availBal = fromAcc?.balance ?? 0.0;
    final amtVal = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final canSubmit = amtVal > 0 && fromAcc != null && toAcc != null && fromAcc.id != toAcc.id && availBal >= amtVal;

    final dateStr =
        '${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('ট্রান্সফার যোগ করুন', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600)),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const FundTransferReportScreen(),
                ),
              );
            },
            icon: const Icon(Icons.assessment_outlined, size: 17, color: PartnerTheme.primaryBlue),
            label: const Text(
              'রিপোর্ট',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: PartnerTheme.primaryBlue),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, size: 21, color: PartnerTheme.navyBlue),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('ক্যাশ, ব্যাংক এবং বিকাশ/নগদের মধ্যে তাৎক্ষণিক ফান্ড ট্রান্সফার করুন।')),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Screenshot 1 Card: পরিমাণ * + Date Chip + Centered Big ৳ 0 Box
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Text('পরিমাণ ', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                                Text('*', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.primaryBlue.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today_outlined, size: 13, color: PartnerTheme.navyBlue),
                                    const SizedBox(width: 5),
                                    Text(dateStr, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: PartnerTheme.navyBlue)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TextField(
                            controller: _amountCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: '৳ ০',
                              prefixText: '৳ ',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 2. অ্যাভেইলবল ব্যালেন্স line
                  Row(
                    children: [
                      const Icon(Icons.account_balance_wallet_rounded, size: 15, color: PartnerTheme.navyBlue),
                      const SizedBox(width: 6),
                      Text(
                        'অ্যাভেইলবল ব্যালেন্স: ${PartnerFinanceService.formatTaka(availBal)}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: PartnerTheme.navyBlue),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 3. ট্রান্সফার হতে * (3 Toggle Pills: ক্যাশ | ব্যাংক | এমএফএস)
                  const Row(
                    children: [
                      Text('ট্রান্সফার হতে ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      Text('*', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _typePill('cash', 'ক্যাশ', Icons.payments_outlined, _fromType == 'cash', cardBg, borderCol, () {
                        setState(() {
                          _fromType = 'cash';
                          if (_toType == 'cash') _toType = 'bank';
                          _syncDefaultAccountIds();
                        });
                      }),
                      const SizedBox(width: 8),
                      _typePill('bank', 'ব্যাংক', Icons.account_balance_outlined, _fromType == 'bank', cardBg, borderCol, () {
                        setState(() {
                          _fromType = 'bank';
                          if (_toType == 'bank') _toType = 'cash';
                          _syncDefaultAccountIds();
                        });
                      }),
                      const SizedBox(width: 8),
                      _typePill('mfs', 'এমএফএস', Icons.account_balance_wallet_outlined, _fromType == 'mfs', cardBg, borderCol, () {
                        setState(() {
                          _fromType = 'mfs';
                          if (_toType == 'mfs') _toType = 'bank';
                          _syncDefaultAccountIds();
                        });
                      }),
                    ],
                  ),
                  if (_fromType != 'cash') ...[
                    const SizedBox(height: 10),
                    _accountPickTile(
                      label: _fromType == 'bank' ? 'কোন ব্যাংক থেকে *' : 'কোন এমএফএস থেকে *',
                      accountName: fromAcc?.name ?? 'অ্যাকাউন্ট নির্বাচন করুন',
                      icon: _fromType == 'bank' ? Icons.account_balance_outlined : Icons.phone_android_rounded,
                      cardBg: cardBg,
                      fieldBg: fieldBg,
                      borderCol: borderCol,
                      onTap: () => _pickSpecificAccount(isFrom: true),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // 4. ট্রান্সফারে জমা * (3 Toggle Pills: ক্যাশ | ব্যাংক | এমএফএস)
                  const Row(
                    children: [
                      Text('ট্রান্সফারে জমা ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      Text('*', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _typePill('cash', 'ক্যাশ', Icons.payments_outlined, _toType == 'cash', cardBg, borderCol, () {
                        setState(() {
                          _toType = 'cash';
                          if (_fromType == 'cash') _fromType = 'bank';
                          _syncDefaultAccountIds();
                        });
                      }),
                      const SizedBox(width: 8),
                      _typePill('bank', 'ব্যাংক', Icons.account_balance_outlined, _toType == 'bank', cardBg, borderCol, () {
                        setState(() {
                          _toType = 'bank';
                          if (_fromType == 'bank') _fromType = 'cash';
                          _syncDefaultAccountIds();
                        });
                      }),
                      const SizedBox(width: 8),
                      _typePill('mfs', 'এমএফএস', Icons.account_balance_wallet_outlined, _toType == 'mfs', cardBg, borderCol, () {
                        setState(() {
                          _toType = 'mfs';
                          if (_fromType == 'mfs') _fromType = 'cash';
                          _syncDefaultAccountIds();
                        });
                      }),
                    ],
                  ),
                  if (_toType != 'cash') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(_toType == 'bank' ? 'ব্যাংক অ্যাকাউন্ট নির্বাচন করুন ' : 'এমএফএস অ্যাকাউন্ট নির্বাচন করুন ', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const Text('*', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _accountPickTile(
                      label: '',
                      accountName: toAcc?.name ?? (_toType == 'bank' ? 'ব্যাংক অ্যাকাউন্ট নির্বাচন করুন' : 'বিকাশ / নগদ নির্বাচন করুন'),
                      icon: _toType == 'bank' ? Icons.account_balance_outlined : Icons.phone_android_rounded,
                      cardBg: cardBg,
                      fieldBg: fieldBg,
                      borderCol: borderCol,
                      onTap: () => _pickSpecificAccount(isFrom: false),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // 5. নোট (ঐচ্ছিক) Card
                  const Text('নোট (ঐচ্ছিক)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: TextField(
                      controller: _noteCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.edit_note_rounded, size: 20, color: PartnerTheme.navyBlue),
                        hintText: 'নোট (ঐচ্ছিক)',
                        hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                        filled: true,
                        fillColor: fieldBg,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Sticky Bottom Submit Button (⇄ জমা দিন)
          Container(
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(context).padding.bottom + 14),
            color: Colors.transparent,
            child: ElevatedButton.icon(
              onPressed: _submitTransfer,
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('জমা দিন', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: canSubmit ? PartnerTheme.navyBlue : (isDark ? const Color(0xFF334155) : const Color(0xFF8C9AAD)),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typePill(String id, String label, IconData icon, bool selected, Color cardBg, Color borderCol, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? PartnerTheme.navyBlue.withValues(alpha: 0.08) : cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? PartnerTheme.navyBlue : borderCol, width: selected ? 1.5 : 1.0),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: selected ? PartnerTheme.navyBlue : Colors.grey.shade700),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: selected ? PartnerTheme.navyBlue : null),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _accountPickTile({
    required String label,
    required String accountName,
    required IconData icon,
    required Color cardBg,
    required Color fieldBg,
    required Color borderCol,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: PartnerTheme.navyBlue),
              const SizedBox(width: 10),
              Expanded(child: Text(accountName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
              const Icon(Icons.chevron_right_rounded, size: 20, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FUND TRANSFER REPORT SCREEN (ফান্ড ট্রান্সফার রিপোর্ট)
// ─────────────────────────────────────────────────────────────────────────────
class FundTransferReportScreen extends StatefulWidget {
  const FundTransferReportScreen({super.key});

  @override
  State<FundTransferReportScreen> createState() =>
      _FundTransferReportScreenState();
}

class _FundTransferReportScreenState extends State<FundTransferReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _periodMode = 'month'; // day, month, year, custom
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  String _accountFilter = 'all'; // all, cash, bank, mfs

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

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

  void _stepAnchor(int dir) {
    setState(() {
      if (_periodMode == 'day') {
        _anchor = _anchor.add(Duration(days: dir));
      } else if (_periodMode == 'month') {
        _anchor = DateTime(_anchor.year, _anchor.month + dir, 1);
      } else if (_periodMode == 'year') {
        _anchor = DateTime(_anchor.year + dir, 1, 1);
      }
    });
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

  bool _isTransferTx(LedgerTransaction t) {
    final lowerId = t.id.toLowerCase();
    final lowerName = t.customerName.toLowerCase();
    final lowerNote = t.note.toLowerCase();
    return lowerId.startsWith('trf') ||
        lowerName.contains('ট্রান্সফার') ||
        lowerName.contains('transfer') ||
        lowerNote.contains('ট্রান্সফার') ||
        lowerNote.contains('transfer');
  }

  Future<void> _export(
    List<LedgerTransaction> list,
    double totalAmt, {
    required bool isExcel,
  }) async {
    try {
      final rows = list.map((t) {
        return [
          t.id,
          t.customerName,
          PartnerFinanceService.accountTypeLabel(t.accountType),
          t.note,
          PartnerFinanceService.formatBnDateTime(t.timestamp),
          PartnerFinanceService.formatTaka(t.amount),
        ];
      }).toList();
      const headers = ['আইডি', 'বিবরণ', 'অ্যাকাউন্ট', 'নোট', 'তারিখ', 'টাকা'];
      final totals = [
        'মোট এন্ট্রি: ${PartnerFinanceService.toBn(list.length)}টি',
        'মোট ট্রান্সফার: ${PartnerFinanceService.formatTaka(totalAmt)}',
      ];
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'ফান্ড ট্রান্সফার রিপোর্ট ($_rangeHeaderText)',
          headers: headers,
          rows: rows,
          totals: totals,
          filePrefix: 'fund-transfer-report',
        );
      } else {
        await ReportExport.sharePdf(
          title: 'ফান্ড ট্রান্সফার রিপোর্ট ($_rangeHeaderText)',
          subtitle: 'মোট এন্ট্রি: ${PartnerFinanceService.toBn(list.length)}টি',
          headers: headers,
          rows: rows,
          totals: totals,
          filePrefix: 'fund-transfer-report',
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('রিপোর্ট তৈরি করা যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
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
    final q = _searchQuery.trim().toLowerCase();
    final transfers = PartnerFinanceService.transactions.where((t) {
      if (!_isTransferTx(t)) return false;
      if (bounds.start != null && t.timestamp.isBefore(bounds.start!)) return false;
      if (bounds.end != null && t.timestamp.isAfter(bounds.end!)) return false;
      if (_accountFilter != 'all' && t.accountType != _accountFilter) return false;
      if (q.isNotEmpty) {
        final hit = t.id.toLowerCase().contains(q) ||
            t.customerName.toLowerCase().contains(q) ||
            t.note.toLowerCase().contains(q) ||
            t.accountType.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final totalIn = transfers
        .where((t) => t.type == TransactionType.cashIn)
        .fold(0.0, (s, t) => s + t.amount);
    final totalOut = transfers
        .where((t) => t.type != TransactionType.cashIn)
        .fold(0.0, (s, t) => s + t.amount);
    final displayTotal = totalOut > 0 ? totalOut : totalIn;
    final canStep =
        _periodMode == 'day' || _periodMode == 'month' || _periodMode == 'year';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ফান্ড ট্রান্সফার রিপোর্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, color: PartnerTheme.dangerRose),
            onPressed: () => _export(transfers, displayTotal, isExcel: false),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, color: PartnerTheme.primaryEmerald),
            onPressed: () => _export(transfers, displayTotal, isExcel: true),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── TOP: Date Stepper + 4 Tabs + Search + Account Filter ─────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryBlue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: canStep ? () => _stepAnchor(-1) : null,
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          color: canStep ? Colors.white : Colors.white30,
                          size: 24,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _rangeHeaderText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: canStep ? () => _stepAnchor(1) : null,
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: canStep ? Colors.white : Colors.white30,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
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
                                    color: _periodMode == key ? Colors.white : PartnerTheme.primaryBlue,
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
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'আইডি, অ্যাকাউন্ট বা নোট খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                          prefixIcon: const Icon(Icons.search_rounded, size: 19),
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
                      tooltip: 'অ্যাকাউন্ট ফিল্টার',
                      onSelected: (v) => setState(() => _accountFilter = v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'all', child: Text('সব অ্যাকাউন্ট')),
                        PopupMenuItem(value: 'cash', child: Text('ক্যাশ')),
                        PopupMenuItem(value: 'bank', child: Text('ব্যাংক')),
                        PopupMenuItem(value: 'mfs', child: Text('এমএফএস (বিকাশ/নগদ)')),
                      ],
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: _accountFilter == 'all'
                              ? cardBg
                              : PartnerTheme.primaryBlue.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _accountFilter == 'all' ? borderCol : PartnerTheme.primaryBlue,
                          ),
                        ),
                        child: Icon(
                          Icons.filter_list_rounded,
                          size: 20,
                          color: _accountFilter == 'all' ? mutedCol : PartnerTheme.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Summary Strip ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: PartnerTheme.primaryBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PartnerTheme.primaryBlue.withValues(alpha: 0.2)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'মোট ফান্ড ট্রান্সফার',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        PartnerFinanceService.formatTaka(displayTotal),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderCol),
                    ),
                    child: Text(
                      '${PartnerFinanceService.toBn(transfers.length)}টি এন্ট্রি',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Transfer History List ─────────────────────────────────────────
          Expanded(
            child: transfers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.swap_horiz_rounded, size: 42, color: mutedCol.withValues(alpha: 0.5)),
                        const SizedBox(height: 8),
                        Text(
                          'এই সময়কালে কোনো ফান্ড ট্রান্সফার পাওয়া যায়নি',
                          style: TextStyle(fontSize: 13, color: mutedCol, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                    itemCount: transfers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final t = transfers[i];
                      final isIn = t.type == TransactionType.cashIn;
                      final accent = isIn ? PartnerTheme.primaryEmerald : PartnerTheme.primaryBlue;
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
                              child: Icon(Icons.swap_horiz_rounded, size: 19, color: accent),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.customerName,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'ID: ${t.id} • ${PartnerFinanceService.accountTypeLabel(t.accountType)}',
                                    style: TextStyle(fontSize: 10.5, color: mutedCol, fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (t.note.isNotEmpty)
                                    Text(
                                      t.note,
                                      style: TextStyle(fontSize: 10.5, color: mutedCol),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  Text(
                                    PartnerFinanceService.formatBnDateTime(t.timestamp),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: PartnerTheme.primaryBlue,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              PartnerFinanceService.formatTaka(t.amount),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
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
