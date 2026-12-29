import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'add_account_screen.dart';
import 'purchase_expense_history_screen.dart';

class ShopExpenseScreen extends StatefulWidget {
  const ShopExpenseScreen({super.key});

  @override
  State<ShopExpenseScreen> createState() => _ShopExpenseScreenState();
}

class _ShopExpenseScreenState extends State<ShopExpenseScreen> {
  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();


  static const List<String> _defaultCategories = [
    'দোকান ভাড়া',
    'কর্মচারী বেতন',
    'বিদ্যুৎ বিল',
    'গ্যাস ও পানির বিল',
    'ইন্টারনেট ও মোবাইল বিল',
    'পরিষ্কার-পরিচ্ছন্নতা (Cleaning Cost)',
    'কুরিয়ার ও ডেলিভারি',
    'পরিবহন ও যাতায়াত',
    'প্যাকেজিং ও পলিথিন',
    'দোকান আপ্যায়ন / নাস্তা',
    'মেরামত ও রক্ষণাবেক্ষণ',
    'বিজ্ঞাপন ও মার্কেটিং',
    'স্টেশনারি ও প্রিন্টিং',
    'মালিকের উত্তোলন (Drawings)',
    'অন্যান্য খরচ',
  ];

  final List<String> _customCategories = [];
  final Set<String> _disabledCategories = {};
  String _selectedCategory = 'কর্মচারী বেতন';
  String _providerType = 'cash'; // 'cash' | 'bank' | 'mfs'
  PaymentAccount? _selectedAccount;
  DateTime _selectedDate = DateTime.now();
  bool _saving = false;

  List<String> get _categories {
    // API expense categories win; preset labels only when the server
    // has none yet (they are picker presets, not saved data).
    final apiCats = PartnerFinanceService.expenseCategoryNames;
    final base = apiCats.isNotEmpty ? apiCats : _defaultCategories;
    return [
      ..._customCategories.where((c) => !base.contains(c)),
      ...base,
    ].where((c) => !_disabledCategories.contains(c)).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadCustomCategories();
  }

  Future<void> _loadCustomCategories() async {}

  // Custom category applies to this expense (sent to cashbook API);
  // the category list itself is not persisted locally.
  Future<void> _saveCustomCategories() async {}

  @override
  void dispose() {
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  void _selectProviderType(String type) {
    setState(() {
      _providerType = type;
      if (type == 'cash') {
        _selectedAccount = null;
      } else {
        // Clear previous account if it doesn't match the newly picked type
        if (_selectedAccount?.type != type) {
          _selectedAccount = null;
        }
      }
    });
  }

  // ── Category Picker Modal ───────────────────────────────────────────────────
  Future<void> _openCategoryPicker() async {
    String query = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final bg = isDark ? const Color(0xFF111C33) : Colors.white;
          final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
          final filtered = _categories
              .where((c) => query.isEmpty || c.toLowerCase().contains(query.toLowerCase()))
              .toList();

          return Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: borderCol, borderRadius: BorderRadius.circular(2)),
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text('খরচের ক্যাটাগরি নির্বাচন', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    ),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final added = await _addCustomCategoryDialog();
                        if (added != null && ctx.mounted) {
                          setSheetState(() {});
                          Navigator.pop(ctx);
                        }
                      },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('নতুন খাত', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D438A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (v) => setSheetState(() => query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'খুঁজুন...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.45),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final cat = filtered[i];
                      final sel = cat == _selectedCategory;
                      return InkWell(
                        onTap: () {
                          setState(() => _selectedCategory = cat);
                          Navigator.pop(ctx);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: sel ? const Color(0xFF1D438A).withValues(alpha: 0.08) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: sel ? const Color(0xFF1D438A) : borderCol),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.category_outlined, size: 18, color: sel ? const Color(0xFF1D438A) : Colors.grey),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  cat,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: sel ? FontWeight.w600 : FontWeight.w600,
                                    color: sel ? const Color(0xFF1D438A) : null,
                                  ),
                                ),
                              ),
                              if (sel) const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF1D438A)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<String?> _addCustomCategoryDialog() async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('নতুন খরচের খাত', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'খাতের নাম',
            hintText: 'যেমন: ইন্টারনেট বিল',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx, name);
            },
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
    if (created != null && created.isNotEmpty && mounted) {
      setState(() {
        if (!_categories.contains(created)) _customCategories.insert(0, created);
        // Persist as an expense category on the server.
        PartnerFinanceService.addCategory(created, type: 'expense');
        _selectedCategory = created;
      });
      await _saveCustomCategories();
      return created;
    }
    return null;
  }

  // ── Bank / MFS Account Picker Modal (Matching Screenshot 2) ─────────────────
  Future<void> _openAccountPicker() async {
    final isBank = _providerType == 'bank';
    String query = '';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final bg = isDark ? const Color(0xFF111C33) : Colors.white;
          final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
          final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

          final allTypeAccounts = PartnerFinanceService.accounts
              .where((a) => a.type == _providerType)
              .toList();
          final filtered = allTypeAccounts.where((a) {
            final q = query.toLowerCase();
            if (q.isEmpty) return true;
            return a.name.toLowerCase().contains(q) ||
                (a.provider?.toLowerCase().contains(q) ?? false) ||
                (a.accountNumber?.toLowerCase().contains(q) ?? false);
          }).toList();
          final totalBal = allTypeAccounts.fold<double>(0, (s, a) => s + a.balance);

          return Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: borderCol, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                // Header Row: Title + "+ ব্যাংক যোগ করুন" button + Close X
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isBank ? 'ব্যাংক অ্যাকাউন্ট\nনির্বাচন করুন' : 'মোবাইল ব্যাংকিং\nনির্বাচন করুন',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.2),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AddAccountScreen()),
                        );
                        if (ctx.mounted) setSheetState(() {});
                      },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(
                        isBank ? 'ব্যাংক যোগ করুন' : 'অ্যাকাউন্ট যোগ করুন',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF28559A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Search bar
                TextField(
                  onChanged: (v) => setSheetState(() => query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'খুঁজুন...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: isDark ? borderCol : const Color(0xFF475569)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Count pill + Total balance
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF28559A).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isBank ? Icons.account_balance_rounded : Icons.phone_android_rounded,
                            size: 14,
                            color: const Color(0xFF28559A),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${isBank ? 'ব্যাংক' : 'মোবাইল ব্যাংকিং'}: ${PartnerFinanceService.toBn(allTypeAccounts.length)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF28559A)),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'মোট: ${PartnerFinanceService.formatTaka(totalBal)}',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Account Cards List
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        isBank ? 'কোনো ব্যাংক অ্যাকাউন্ট পাওয়া যায়নি' : 'কোনো মোবাইল ব্যাংকিং অ্যাকাউন্ট পাওয়া যায়নি',
                        style: TextStyle(fontSize: 12.5, color: mutedCol),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.42),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final acc = filtered[i];
                        final sel = _selectedAccount?.id == acc.id;
                        final accNo = (acc.accountNumber != null && acc.accountNumber!.isNotEmpty)
                            ? acc.accountNumber!
                            : 'N/A';
                        final providerName = (acc.provider != null && acc.provider!.isNotEmpty)
                            ? acc.provider!
                            : acc.name;

                        return InkWell(
                          onTap: () {
                            setState(() => _selectedAccount = acc);
                            Navigator.pop(ctx);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: sel ? const Color(0xFF28559A).withValues(alpha: 0.06) : bg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: sel ? const Color(0xFF28559A) : borderCol,
                                width: sel ? 1.6 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                _accountBrandLogo(acc, isBank),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'অ্যাকাউন্ট নং: $accNo',
                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'নাম: ${acc.name}',
                                        style: TextStyle(fontSize: 11.5, color: mutedCol, fontWeight: FontWeight.w600),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${isBank ? 'ব্যাংকের নাম' : 'মাধ্যম'}: $providerName',
                                        style: TextStyle(fontSize: 11, color: mutedCol),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      PartnerFinanceService.formatTaka(acc.balance),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF16A34A),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Icon(
                                      sel ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
                                      size: 18,
                                      color: sel ? const Color(0xFF28559A) : mutedCol,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সঠিক টাকার পরিমাণ লিখুন')),
      );
      return;
    }
    if (_providerType != 'cash' && _selectedAccount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_providerType == 'bank' ? 'অনুগ্রহ করে ব্যাংক নির্বাচন করুন' : 'অনুগ্রহ করে মোবাইল ব্যাংকিং নির্বাচন করুন'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final isDrawing = _selectedCategory.contains('উত্তোলন');
    final note = _noteCtrl.text.trim();
    final accLabel = _selectedAccount != null ? ' (${_selectedAccount!.name})' : '';
    final title = note.isEmpty ? '$_selectedCategory$accLabel' : '$_selectedCategory — $note';

    final ok = await PartnerFinanceService.addExpense(
      title: title,
      amount: amt,
      accountType: _providerType,
      accountId: _selectedAccount?.id,
      note: note.isEmpty ? 'খাত: $_selectedCategory$accLabel' : note,
      isOwnerDrawing: isDrawing,
      date: _selectedDate,
      category: _selectedCategory,
    );

    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${PartnerFinanceService.formatTaka(amt)} খরচ সংরক্ষণ হয়েছে!'),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final surfaceBg = isDark ? const Color(0xFF0D1526) : const Color(0xFFF5F7FB);

    final amtVal = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    final canSubmit = !_saving && amtVal > 0 && (_providerType == 'cash' || _selectedAccount != null);

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        title: const Text('খরচ যোগ করুন', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'খরচ হিস্ট্রি',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PurchaseExpenseHistoryScreen(initialTab: 2)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Hero Amount + Date Card (Matching Screenshot 1)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Text('পরিমাণ', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                Text(' *', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF28559A).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.calendar_today_rounded, size: 13, color: Color(0xFF1D438A)),
                                    const SizedBox(width: 6),
                                    Text(
                                      _formatDate(_selectedDate),
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF1D438A)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1A2640) : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('৳ ', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                              IntrinsicWidth(
                                child: TextField(
                                  controller: _amtCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textAlign: TextAlign.center,
                                  onChanged: (_) => setState(() {}),
                                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
                                  decoration: const InputDecoration(
                                    hintText: '0',
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(vertical: 6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Category Picker Tile
                  const Row(
                    children: [
                      Text('ক্যাটাগরি', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      Text(' *', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _openCategoryPicker,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.category_outlined, size: 20, color: Color(0xFF28559A)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _selectedCategory,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: mutedCol),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. Provider Selector (ক্যাশ | ব্যাংক | মোবাইল ব্যাংকিং)
                  const Row(
                    children: [
                      Text('প্রদানকারী', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      Text(' *', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _providerBtn('cash', 'ক্যাশ', cardBg, borderCol),
                      const SizedBox(width: 8),
                      _providerBtn('bank', 'ব্যাংক', cardBg, borderCol),
                      const SizedBox(width: 8),
                      _providerBtn('mfs', 'মোবাইল ব্যাংকিং', cardBg, borderCol),
                    ],
                  ),

                  // 4. Available Cash Balance Card (when ক্যাশ is selected) OR Bank/MFS Account Selector
                  if (_providerType == 'cash') ...[
                    const SizedBox(height: 12),
                    Builder(
                      builder: (_) {
                        final availCash = PartnerFinanceService.cashBalance;
                        final entered = double.tryParse(_amtCtrl.text.trim()) ?? 0;
                        final isLow = entered > availCash;
                        final accentCol = isLow ? PartnerTheme.dangerRose : PartnerTheme.primaryEmerald;
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: accentCol.withValues(alpha: isDark ? 0.14 : 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: accentCol.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: accentCol.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(Icons.account_balance_wallet_rounded, size: 18, color: accentCol),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'বর্তমান ক্যাশ ব্যালেন্স',
                                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedCol),
                                    ),
                                    if (isLow)
                                      const Text(
                                        'খরচের পরিমাণ ক্যাশ ব্যালেন্সের চেয়ে বেশি',
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: PartnerTheme.dangerRose),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                PartnerFinanceService.formatTaka(availCash),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: accentCol,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          _providerType == 'bank' ? 'ব্যাংকের নাম' : 'মোবাইল ব্যাংকিংয়ের নাম',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const Text(' *', style: TextStyle(color: PartnerTheme.dangerRose, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _openAccountPicker,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _selectedAccount != null ? const Color(0xFF28559A) : borderCol,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (_selectedAccount != null)
                              _accountBrandLogo(_selectedAccount!, _providerType == 'bank', size: 32)
                            else
                              Icon(
                                _providerType == 'bank' ? Icons.account_balance_rounded : Icons.phone_android_rounded,
                                size: 20,
                                color: const Color(0xFF28559A),
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _selectedAccount != null
                                    ? '${_selectedAccount!.name} (${PartnerFinanceService.formatTaka(_selectedAccount!.balance)})'
                                    : (_providerType == 'bank' ? 'ব্যাংকের নাম' : 'মোবাইল ব্যাংকিংয়ের নাম'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: _selectedAccount != null ? FontWeight.w700 : FontWeight.w500,
                                  color: _selectedAccount != null ? null : mutedCol,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: mutedCol),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // 5. Optional Note Card
                  const Text('নোট (ঐচ্ছিক)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderCol),
                    ),
                    child: TextField(
                      controller: _noteCtrl,
                      maxLines: 3,
                      minLines: 2,
                      decoration: InputDecoration(
                        hintText: 'নোট (ঐচ্ছিক)',
                        hintStyle: TextStyle(color: mutedCol, fontSize: 13.5),
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(bottom: 18),
                          child: Icon(Icons.assignment_outlined, size: 20, color: Color(0xFF28559A)),
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Pinned Bottom Submit Button (জমা দিন)
          Container(
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(top: BorderSide(color: borderCol)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: canSubmit ? _submit : null,
                icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
                label: const Text('জমা দিন', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF28559A),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFF28559A).withValues(alpha: 0.45),
                  disabledForegroundColor: Colors.white70,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountBrandLogo(PaymentAccount acc, bool isBank, {double size = 46}) {
    final key = '${acc.provider ?? ''} ${acc.name}'.toLowerCase();
    Color bg = isBank ? const Color(0xFF1D438A) : const Color(0xFF4F46E5);
    Color accent = const Color(0xFFF59E0B);
    String shortLabel = isBank ? 'BANK' : 'MFS';

    if (key.contains('brac') || key.contains('ব্র্যাক')) {
      bg = const Color(0xFF005BAC);
      accent = const Color(0xFFF7B500);
      shortLabel = 'BRAC';
    } else if (key.contains('dbbl') || key.contains('dutch') || key.contains('ডাচ')) {
      bg = const Color(0xFF006A4E);
      accent = const Color(0xFFE11D48);
      shortLabel = 'DBBL';
    } else if (key.contains('islami') || key.contains('ইসলামী')) {
      bg = const Color(0xFF047857);
      accent = const Color(0xFFF59E0B);
      shortLabel = 'IBBL';
    } else if (key.contains('city') || key.contains('সিটি')) {
      bg = const Color(0xFFDC2626);
      accent = const Color(0xFF1E293B);
      shortLabel = 'CITY';
    } else if (key.contains('sonali') || key.contains('সোনালী')) {
      bg = const Color(0xFFB45309);
      accent = const Color(0xFF065F46);
      shortLabel = 'SBL';
    } else if (key.contains('prime') || key.contains('প্রাইম')) {
      bg = const Color(0xFF0369A1);
      accent = const Color(0xFF38BDF8);
      shortLabel = 'PRIME';
    } else if (key.contains('ebl') || key.contains('eastern')) {
      bg = const Color(0xFF1D4ED8);
      accent = const Color(0xFFFACC15);
      shortLabel = 'EBL';
    } else if (key.contains('bkash') || key.contains('বিকাশ')) {
      bg = const Color(0xFFE2136E);
      accent = const Color(0xFFFFFFFF);
      shortLabel = 'bKash';
    } else if (key.contains('nagad') || key.contains('নগদ')) {
      bg = const Color(0xFFEA580C);
      accent = const Color(0xFFFACC15);
      shortLabel = 'Nagad';
    } else if (key.contains('rocket') || key.contains('রকেট')) {
      bg = const Color(0xFF7E22CE);
      accent = const Color(0xFFE9D5FF);
      shortLabel = 'Rocket';
    } else if (key.contains('upay') || key.contains('উপায়')) {
      bg = const Color(0xFF0284C7);
      accent = const Color(0xFFFACC15);
      shortLabel = 'Upay';
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [bg, bg.withValues(alpha: 0.82)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isBank ? Icons.account_balance_rounded : Icons.phone_android_rounded,
            color: Colors.white,
            size: size * 0.36,
          ),
          Text(
            shortLabel,
            style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.19,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.clip,
          ),
        ],
      ),
    );
  }

  Widget _providerBtn(String type, String label, Color cardBg, Color borderCol) {
    final active = _providerType == type;
    return Expanded(
      child: InkWell(
        onTap: () => _selectProviderType(type),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF28559A).withValues(alpha: 0.14) : cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? const Color(0xFF1D438A) : borderCol,
              width: active ? 1.6 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: active ? const Color(0xFF1D438A) : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
