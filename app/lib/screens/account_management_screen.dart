import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_picker_sheet.dart';
import 'account_history_screen.dart';
import 'transfer_screen.dart';
import 'add_account_screen.dart';

class AccountManagementScreen extends StatefulWidget {
  const AccountManagementScreen({super.key});

  @override
  State<AccountManagementScreen> createState() => _AccountManagementScreenState();
}

class _AccountManagementScreenState extends State<AccountManagementScreen> {
  bool _hideBalance = false;

  String _mask(double amt) =>
      _hideBalance ? '৳ •••••' : PartnerFinanceService.formatTaka(amt);

  Future<void> _openTransferPage() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddTransferScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _openAddAccountPage() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddAccountScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _openTotalReport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AccountTotalReportScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openHistory(String accountType, {PaymentAccount? account}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AccountHistoryScreen(
          accountType: accountType,
          account: account,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openEditAccount(PaymentAccount acc) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _EditAccountPage(account: acc)),
    );
    if (updated == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${acc.name} সফলভাবে আপডেট হয়েছে ✓'),
          backgroundColor: PartnerTheme.primaryEmerald,
        ),
      );
    }
  }

  Future<void> _onPillTap(String type) async {
    if (type == 'cash') {
      await _openHistory('cash');
      return;
    }
    final picked = await showPaymentAccountPicker(
      context: context,
      providerType: type,
      onSeeMore: () => _openHistory(type),
    );
    if (picked != null && mounted) {
      await _openHistory(picked.type, account: picked);
    } else if (mounted) {
      setState(() {});
    }
  }

  Widget _accountPill(String type, IconData icon, String title, String value) {
    return InkWell(
      onTap: () => _onPillTap(type),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white70, size: 14),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final totalBalance = PartnerFinanceService.totalBalance;
    final cashBal = PartnerFinanceService.cashBalance;
    final bankBal = PartnerFinanceService.bankBalance;
    final mfsBal = PartnerFinanceService.mfsBalance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('মোট ব্যালেন্স ও অ্যাকাউন্ট', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'রিপোর্ট',
            onPressed: _openTotalReport,
            icon: const Icon(Icons.assessment_outlined, size: 21),
          ),
          TextButton.icon(
            onPressed: _openTransferPage,
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('ট্রান্সফার', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          // ── Balance Card (Moved from Home: Total Balance + Report + Cash/Bank/MFS) ──
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111C33) : const Color(0xFF0C2340),
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x280C2340),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'মোট ব্যালেন্স',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => setState(() => _hideBalance = !_hideBalance),
                          child: Icon(
                            _hideBalance
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: _openTotalReport,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.assessment_outlined, size: 14, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'রিপোর্ট',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _mask(totalBalance),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _accountPill(
                        'cash',
                        Icons.account_balance_wallet_outlined,
                        'ক্যাশ',
                        _mask(cashBal),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _accountPill(
                        'bank',
                        Icons.account_balance_outlined,
                        'ব্যাংক',
                        _mask(bankBal),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _accountPill(
                        'mfs',
                        Icons.phone_android_rounded,
                        'মোবাইল ব্যাংকিং',
                        _mask(mfsBal),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'সব অ্যাকাউন্ট',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          ...PartnerFinanceService.accounts.map((acc) {
            final metaParts = [
              if (acc.provider != null && acc.provider!.isNotEmpty) acc.provider!,
              if (acc.accountNumber != null && acc.accountNumber!.isNotEmpty) acc.accountNumber!,
              'হিস্ট্রি দেখতে ট্যাপ করুন ›',
            ];

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openHistory(acc.type, account: acc),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    children: [
                      if (acc.type == 'cash')
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: PartnerTheme.primaryBlue,
                            size: 21,
                          ),
                        )
                      else
                        buildAccountBrandLogo(acc, acc.type == 'bank', size: 42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(acc.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                            const SizedBox(height: 2),
                            Text(metaParts.join(' • '), style: const TextStyle(fontSize: 10.5, color: Colors.grey), overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(PartnerFinanceService.formatTaka(acc.balance), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      if (acc.type == 'bank' || acc.type == 'mfs') ...[
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'এডিট করুন',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: PartnerTheme.primaryBlue,
                          ),
                          onPressed: () => _openEditAccount(acc),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddAccountPage,
        icon: const Icon(Icons.add_rounded),
        label: const Text('নতুন অ্যাকাউন্ট', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class _EditAccountPage extends StatefulWidget {
  final PaymentAccount account;

  const _EditAccountPage({required this.account});

  @override
  State<_EditAccountPage> createState() => _EditAccountPageState();
}

class _EditAccountPageState extends State<_EditAccountPage> {
  static const Color _deepNavy = Color(0xFF0C2E6B);
  static const List<String> _bankProviders = [
    'ডাচ-বাংলা ব্যাংক (DBBL)',
    'ইসলামী ব্যাংক বাংলাদেশ',
    'ব্র্যাক ব্যাংক পিএলসি',
    'দ্য সিটি ব্যাংক',
    'সোনালী ব্যাংক',
    'পূবালী ব্যাংক',
    'ইউনাইটেড কমার্শিয়াল ব্যাংক (UCB)',
    'প্রাইম ব্যাংক',
    'ইস্টার্ন ব্যাংক (EBL)',
  ];
  static const List<String> _mfsProviders = [
    'বিকাশ (bKash)',
    'নগদ (Nagad)',
    'রকেট (Rocket)',
    'উপায় (Upay)',
    'ট্যাপ (Tap)',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _branchCtrl;
  late final TextEditingController _numberCtrl;
  late final TextEditingController _balanceCtrl;
  late String _selectedBankProvider;
  late String _selectedMfsProvider;
  bool _saving = false;

  bool get _isBank => widget.account.type == 'bank';

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.account.name);
    _numberCtrl =
        TextEditingController(text: widget.account.accountNumber ?? '');
    _balanceCtrl = TextEditingController(
      text: widget.account.balance.toStringAsFixed(2),
    );

    final rawProv = (widget.account.provider ?? '').trim();
    final parts = rawProv.split('•');
    final bankPart = parts.first.trim();
    final branchPart = parts.length > 1 ? parts.sublist(1).join('•').trim() : '';
    _branchCtrl = TextEditingController(text: branchPart);

    // Match previously saved Bank name
    final bankLow = bankPart.toLowerCase();
    if (bankPart.isNotEmpty) {
      final matchedBank = _bankProviders.where((b) {
        final bLow = b.toLowerCase();
        return bLow == bankLow ||
            bLow.contains(bankLow) ||
            bankLow.contains(bLow.split(' ').first);
      }).firstOrNull;
      _selectedBankProvider = matchedBank ?? bankPart;
    } else {
      _selectedBankProvider = _bankProviders.first;
    }

    // Match previously saved MFS provider
    final mfsLow = rawProv.toLowerCase();
    if (mfsLow.contains('nagad') || mfsLow.contains('নগদ')) {
      _selectedMfsProvider = 'নগদ (Nagad)';
    } else if (mfsLow.contains('rocket') || mfsLow.contains('রকেট')) {
      _selectedMfsProvider = 'রকেট (Rocket)';
    } else if (mfsLow.contains('upay') || mfsLow.contains('উপায়')) {
      _selectedMfsProvider = 'উপায় (Upay)';
    } else if (mfsLow.contains('tap') || mfsLow.contains('ট্যাপ')) {
      _selectedMfsProvider = 'ট্যাপ (Tap)';
    } else {
      _selectedMfsProvider = 'বিকাশ (bKash)';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _branchCtrl.dispose();
    _numberCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  Widget _fieldLabel(String text, {bool requiredField = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).textTheme.bodyMedium?.color,
          ),
          children: [
            if (requiredField)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: PartnerTheme.dangerRose),
              ),
          ],
        ),
      ),
    );
  }

  InputDecoration _cleanDecoration({
    required Color cardBg,
    required Color borderCol,
    required Widget prefixIcon,
    Widget? suffixIcon,
    String? hintText,
  }) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: cardBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderCol),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderCol),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _deepNavy, width: 1.5),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final bal = double.tryParse(_balanceCtrl.text.trim());
    final branch = _branchCtrl.text.trim();
    final providerVal = _isBank
        ? (branch.isEmpty
            ? _selectedBankProvider
            : '$_selectedBankProvider • $branch')
        : _selectedMfsProvider;
    final ok = await PartnerFinanceService.updateAccount(
      widget.account.id,
      name: _nameCtrl.text.trim(),
      provider: providerVal,
      accountNumber: _numberCtrl.text.trim(),
      balance: bal,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg =
        isDark ? const Color(0xFF0D1526) : const Color(0xFFF4F6FA);
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol =
        isDark ? const Color(0xFF23304A) : const Color(0xFFE5EAF2);

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          _isBank ? 'ব্যাংক অ্যাকাউন্ট আপডেট করুন' : 'এমএফএস অ্যাকাউন্ট আপডেট করুন',
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _fieldLabel('অ্যাকাউন্ট হোল্ডারের নাম', requiredField: true),
            TextFormField(
              controller: _nameCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              decoration: _cleanDecoration(
                cardBg: cardBg,
                borderCol: borderCol,
                prefixIcon: const Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: _deepNavy,
                ),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'নাম লিখুন' : null,
            ),
            const SizedBox(height: 16),

            _fieldLabel(
              _isBank ? 'ব্যাংক অ্যাকাউন্ট নম্বর' : 'এমএফএস মোবাইল নম্বর',
              requiredField: true,
            ),
            TextFormField(
              controller: _numberCtrl,
              keyboardType:
                  _isBank ? TextInputType.text : TextInputType.phone,
              inputFormatters: _isBank
                  ? null
                  : [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              decoration: _cleanDecoration(
                cardBg: cardBg,
                borderCol: borderCol,
                hintText: _isBank ? 'অ্যাকাউন্ট নম্বর' : '01XXXXXXXXX',
                prefixIcon: Icon(
                  _isBank
                      ? Icons.numbers_rounded
                      : Icons.phone_android_rounded,
                  size: 20,
                  color: _deepNavy,
                ),
                suffixIcon: const Icon(
                  Icons.how_to_reg_rounded,
                  size: 20,
                  color: _deepNavy,
                ),
              ),
              validator: (v) {
                final val = (v ?? '').trim();
                if (val.isEmpty) return 'নম্বর লিখুন';
                if (!_isBank && val.length != 11) {
                  return '১১ সংখ্যার মোবাইল নম্বর দিন';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            _fieldLabel(
              _isBank ? 'ব্যাংকের নাম' : 'এমএফএস প্রদানকারী',
              requiredField: true,
            ),
            if (_isBank) ...[
              Builder(
                builder: (_) {
                  final bankList = _bankProviders.contains(_selectedBankProvider)
                      ? _bankProviders
                      : [_selectedBankProvider, ..._bankProviders];
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedBankProvider,
                    isExpanded: true,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: cardBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                    ),
                    items: bankList.map((b) {
                      final previewAcc = PaymentAccount(
                        id: b,
                        name: b,
                        type: 'bank',
                        provider: b,
                        balance: 0,
                      );
                      return DropdownMenuItem<String>(
                        value: b,
                        child: Row(
                          children: [
                            buildAccountBrandLogo(previewAcc, true, size: 30),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                b,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedBankProvider = v);
                    },
                  );
                },
              ),
              const SizedBox(height: 14),
              _fieldLabel('শাখার নাম (ঐচ্ছিক)'),
              TextFormField(
                controller: _branchCtrl,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                decoration: _cleanDecoration(
                  cardBg: cardBg,
                  borderCol: borderCol,
                  hintText: 'যেমন: মিরপুর শাখা, ঢাকা',
                  prefixIcon: const Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: _deepNavy,
                  ),
                ),
              ),
            ] else
              DropdownButtonFormField<String>(
                initialValue: _selectedMfsProvider,
                isExpanded: true,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: cardBg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderCol),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderCol),
                  ),
                ),
                items: _mfsProviders.map((p) {
                  final previewAcc = PaymentAccount(
                    id: p,
                    name: p,
                    type: 'mfs',
                    provider: p,
                    balance: 0,
                  );
                  return DropdownMenuItem<String>(
                    value: p,
                    child: Row(
                      children: [
                        buildAccountBrandLogo(previewAcc, false, size: 30),
                        const SizedBox(width: 10),
                        Text(
                          p,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedMfsProvider = v);
                },
              ),
            const SizedBox(height: 16),

            _fieldLabel('বর্তমান ব্যালেন্স'),
            TextFormField(
              controller: _balanceCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              decoration: _cleanDecoration(
                cardBg: cardBg,
                borderCol: borderCol,
                prefixIcon: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 20,
                  color: _deepNavy,
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: _deepNavy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'আপডেট করুন',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
