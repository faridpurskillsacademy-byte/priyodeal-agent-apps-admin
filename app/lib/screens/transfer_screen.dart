import 'package:flutter/material.dart';
import '../services/finance_service.dart';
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
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const Divider(),
            ...list.map((a) => ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: const Icon(Icons.account_balance_wallet_outlined, color: PartnerTheme.primaryBlue),
              title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
              trailing: Text(PartnerFinanceService.formatTaka(a.balance), style: const TextStyle(fontWeight: FontWeight.w900, color: PartnerTheme.primaryBlue)),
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
        title: const Text('ট্রান্সফার যোগ করুন', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
        actions: [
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
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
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
              label: const Text('জমা দিন', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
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
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: selected ? PartnerTheme.navyBlue : null),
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
