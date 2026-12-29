import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_picker_sheet.dart';

import 'package:flutter/widget_previews.dart';

@Preview(name: 'Cash Closing Screen', size: Size(390, 844))
Widget cashClosingPreview() {
  return const MaterialApp(debugShowCheckedModeBanner: false);
}

class AddAccountScreen extends StatefulWidget {
  final String initialType; // 'bank' or 'mfs'

  const AddAccountScreen({super.key, this.initialType = 'bank'});

  @override
  State<AddAccountScreen> createState() => _AddAccountScreenState();
}

class _AddAccountScreenState extends State<AddAccountScreen> {
  late String _accountType; // 'bank' or 'mfs'
  String? _selectedProvider;
  bool _hasCardOrMerchant = false; // For bank: false = কার্ড নেই, true = কার্ড আছে; For mfs: false = পার্সোনাল, true = মার্চেন্ট
  DateTime _openingDate = DateTime.now();

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _numberCtrl = TextEditingController();
  final TextEditingController _openingBalCtrl = TextEditingController(
    text: '0',
  );

  static const List<String> _bankProviders = [
    'ডাচ-বাংলা ব্যাংক (DBBL)',
    'ইসলামী ব্যাংক বাংলাদেশ',
    'ব্র্যাক ব্যাংক পিএলসি',
    'দ্য সিটি ব্যাংক',
    'সোনালী ব্যাংক',
    'পূবালী ব্যাংক',
    'ইউনাইটেড কমার্শিয়াল ব্যাংক (UCB)',
  ];

  static const List<String> _mfsProviders = [
    'বিকাশ (bKash)',
    'নগদ (Nagad)',
    'রকেট (Rocket)',
    'উপায় (Upay)',
    'ট্যাপ (Tap)',
  ];

  @override
  void initState() {
    super.initState();
    _accountType = widget.initialType == 'mfs' ? 'mfs' : 'bank';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _openingDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      setState(() => _openingDate = picked);
    }
  }

  bool _saving = false;

  Future<void> _saveAccount() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('অ্যাকাউন্টের নাম লিখুন!')));
      return;
    }
    setState(() => _saving = true);
    final ok = await PartnerFinanceService.addAccount(
      name: name,
      type: _accountType,
      provider: _selectedProvider,
      accountNumber: _numberCtrl.text.trim(),
      openingBalance: double.tryParse(_openingBalCtrl.text.trim()) ?? 0,
      openingDate: _openingDate,
      hasCardOrMerchant: _hasCardOrMerchant,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('অ্যাকাউন্ট সংরক্ষণ হয়েছে!')));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final fieldBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F5F7);
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final accentColor = _accountType == 'bank'
        ? const Color(0xFF15803D)
        : PartnerTheme.primaryBlue;
    final providerOptions = _accountType == 'bank'
        ? _bankProviders
        : _mfsProviders;
    final canSubmit = _nameCtrl.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _accountType == 'bank'
              ? 'ব্যাংক ম্যানেজমেন্ট'
              : 'এমএফএস (বিকাশ/নগদ) ম্যানেজমেন্ট',
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              child: Column(
                children: [
                  // Minimalist Bank vs MFS Switcher
                  Row(
                    children: [
                      Expanded(
                        child: _modeTab(
                          active: _accountType == 'bank',
                          icon: Icons.account_balance_outlined,
                          label: 'ব্যাংক অ্যাকাউন্ট',
                          accent: const Color(0xFF15803D),
                          cardBg: cardBg,
                          borderCol: borderCol,
                          onTap: () => setState(() {
                            _accountType = 'bank';
                            _selectedProvider = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _modeTab(
                          active: _accountType == 'mfs',
                          icon: Icons.phone_android_rounded,
                          label: 'বিকাশ / নগদ (MFS)',
                          accent: PartnerTheme.primaryBlue,
                          cardBg: cardBg,
                          borderCol: borderCol,
                          onTap: () => setState(() {
                            _accountType = 'mfs';
                            _selectedProvider = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Card 1: অ্যাকাউন্ট বিবরণ (Exact Image 2 Card Style)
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
                            Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.person_outline_rounded,
                                size: 15,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'অ্যাকাউন্ট বিবরণ',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TextField(
                            controller: _nameCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              prefixIcon: Icon(
                                Icons.person_outline_rounded,
                                size: 19,
                                color: mutedCol,
                              ),
                              hintText: 'অ্যাকাউন্টের নাম',
                              hintStyle: TextStyle(
                                fontSize: 12.5,
                                color: mutedCol,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TextField(
                            controller: _numberCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              prefixIcon: Icon(
                                Icons.confirmation_number_outlined,
                                size: 19,
                                color: mutedCol,
                              ),
                              hintText: _accountType == 'bank'
                                  ? 'অ্যাকাউন্ট নম্বর'
                                  : 'বিকাশ / নগদ মোবাইল নম্বর',
                              hintStyle: TextStyle(
                                fontSize: 12.5,
                                color: mutedCol,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Card 2: ব্যাংক নির্বাচন / এমএফএস নির্বাচন (Exact Image 2 Card Style)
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
                            Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                _accountType == 'bank'
                                    ? Icons.account_balance_outlined
                                    : Icons.phone_android_rounded,
                                size: 15,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _accountType == 'bank'
                                  ? 'ব্যাংক নির্বাচন'
                                  : 'মোবাইল ব্যাংকিং নির্বাচন',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${PartnerFinanceService.toBn(providerOptions.length)}টি ${_accountType == 'bank' ? 'ব্যাংক' : 'মাধ্যম'}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: accentColor,
                                ),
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
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedProvider,
                              isExpanded: true,
                              itemHeight: 54,
                              hint: Row(
                                children: [
                                  Icon(
                                    _accountType == 'bank'
                                        ? Icons.account_balance_outlined
                                        : Icons.wallet_rounded,
                                    size: 18,
                                    color: accentColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _accountType == 'bank'
                                        ? 'ব্যাংক নির্বাচন করুন'
                                        : 'এমএফএস মাধ্যম নির্বাচন করুন',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                              ),
                              items: providerOptions.map((b) {
                                final previewAcc = PaymentAccount(
                                  id: b,
                                  name: b,
                                  type: _accountType,
                                  provider: b,
                                );
                                return DropdownMenuItem(
                                  value: b,
                                  child: Row(
                                    children: [
                                      buildAccountBrandLogo(
                                        previewAcc,
                                        _accountType == 'bank',
                                        size: 34,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          b,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedProvider = v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Card 3: ওপেনিং ব্যালেন্স + Date Pill + Centered Big ৳ 0 Box (Exact Image 2 Style)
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
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: accentColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    Icons.calendar_today_outlined,
                                    size: 14,
                                    color: accentColor,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'ওপেনিং ব্যালেন্স',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            InkWell(
                              onTap: _pickDate,
                              child: Row(
                                children: [
                                  Text(
                                    PartnerFinanceService.formatBnDate(
                                      _openingDate,
                                    ),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: accentColor,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.event_note_rounded,
                                    size: 15,
                                    color: accentColor,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TextField(
                            controller: _openingBalCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              prefixText: '৳ ',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Card 4: কার্ড অপশন / অ্যাকাউন্ট ধরন (Exact Image 2 Side-by-Side Buttons)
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
                            Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.credit_card_outlined,
                                size: 15,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _accountType == 'bank'
                                  ? 'কার্ড অপশন'
                                  : 'অ্যাকাউন্টের ধরন',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _optionCard(
                                selected: !_hasCardOrMerchant,
                                icon: _accountType == 'bank'
                                    ? Icons.credit_card_off_outlined
                                    : Icons.person_outline_rounded,
                                label: _accountType == 'bank'
                                    ? 'কার্ড নেই'
                                    : 'পার্সোনাল',
                                accent: accentColor,
                                fieldBg: fieldBg,
                                borderCol: borderCol,
                                onTap: () =>
                                    setState(() => _hasCardOrMerchant = false),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _optionCard(
                                selected: _hasCardOrMerchant,
                                icon: _accountType == 'bank'
                                    ? Icons.credit_card_rounded
                                    : Icons.storefront_outlined,
                                label: _accountType == 'bank'
                                    ? 'কার্ড আছে'
                                    : 'মার্চেন্ট',
                                accent: accentColor,
                                fieldBg: fieldBg,
                                borderCol: borderCol,
                                onTap: () =>
                                    setState(() => _hasCardOrMerchant = true),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Full-Width Save Button (Exact Image 2 Bottom Pill)
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(context).padding.bottom + 14,
            ),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _saveAccount,
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text(
                'সংরক্ষণ করুন',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: canSubmit
                    ? accentColor
                    : (isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFC6D5C7)),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeTab({
    required bool active,
    required IconData icon,
    required String label,
    required Color accent,
    required Color cardBg,
    required Color borderCol,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.1) : cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? accent : borderCol,
            width: active ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: active ? accent : Colors.grey),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: active ? accent : Colors.grey,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _optionCard({
    required bool selected,
    required IconData icon,
    required String label,
    required Color accent,
    required Color fieldBg,
    required Color borderCol,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.08) : fieldBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : borderCol,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? accent : Colors.grey.shade700,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? accent : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
