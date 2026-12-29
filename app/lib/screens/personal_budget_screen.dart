import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';

class BudgetCategoryItem {
  final String id;
  final String name;
  final double limit;
  final double manualSpent;

  const BudgetCategoryItem({
    required this.id,
    required this.name,
    required this.limit,
    this.manualSpent = 0,
  });

  factory BudgetCategoryItem.fromJson(Map<String, dynamic> j) =>
      BudgetCategoryItem(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        limit: (j['limit'] as num?)?.toDouble() ?? 0,
        manualSpent: (j['manualSpent'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'limit': limit,
        'manualSpent': manualSpent,
      };
}

class PersonalBudgetStore {
  static const String _key = 'personal_budgets_v1';

  static const List<BudgetCategoryItem> _defaults = [
    BudgetCategoryItem(id: 'b_food', name: 'খাবার ও বাজার', limit: 10000),
    BudgetCategoryItem(id: 'b_rent', name: 'বাসা ভাড়া ও বিল', limit: 12000),
    BudgetCategoryItem(id: 'b_transport', name: 'যাতায়াত', limit: 3000),
    BudgetCategoryItem(id: 'b_health', name: 'চিকিৎসা ও ওষুধ', limit: 2500),
    BudgetCategoryItem(id: 'b_savings', name: 'সঞ্চয়', limit: 5000),
  ];

  /// Synced total savings from `personal_savings_entries_v1` so Budget, Home,
  /// and Hisab always display the same adjusted savings amount.
  static double savingsTotalCache = 0;

  static Future<double> refreshSavingsCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('personal_savings_entries_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        double sum = 0;
        for (final item in decoded) {
          if (item is Map) {
            sum += (item['amount'] as num?)?.toDouble() ?? 0;
          }
        }
        savingsTotalCache = sum;
        return sum;
      }
    } catch (_) {}
    savingsTotalCache = 0;
    return 0;
  }

  static Future<List<BudgetCategoryItem>> load() async {
    await refreshSavingsCache();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        final parsed = list
            .whereType<Map>()
            .map((m) => BudgetCategoryItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        final hasSavings = parsed.any(
          (e) => e.id == 'b_savings' || e.name.contains('সঞ্চয়'),
        );
        if (!hasSavings) {
          parsed.add(const BudgetCategoryItem(id: 'b_savings', name: 'সঞ্চয়', limit: 5000));
        }
        return parsed;
      }
    } catch (_) {}
    return List<BudgetCategoryItem>.from(_defaults);
  }

  static Future<void> save(List<BudgetCategoryItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Calculates this month's spent amount for a budget category by matching
  /// expense transactions whose note/title contains the category name, plus any manualSpent.
  /// For the 'সঞ্চয়' category, syncs directly with accumulated savings deposits.
  static double spentForCategory(BudgetCategoryItem item) {
    if (item.id == 'b_savings' || item.name.contains('সঞ্চয়')) {
      return savingsTotalCache + item.manualSpent;
    }
    final now = DateTime.now();
    final keyLow = item.name.trim().toLowerCase();
    final tokens = keyLow
        .split(RegExp(r'[\sও,/]+'))
        .where((t) => t.length >= 2)
        .toList();
    double txSum = 0;
    for (final t in PartnerFinanceService.transactions) {
      if (t.timestamp.year != now.year || t.timestamp.month != now.month) {
        continue;
      }
      if (!PartnerFinanceService.isStrictExpense(t)) continue;
      final hay = '${t.customerName} ${t.note}'.toLowerCase();
      if (hay.contains(keyLow) || tokens.any((tok) => hay.contains(tok))) {
        txSum += t.amount;
      }
    }
    return txSum + item.manualSpent;
  }

  static ({double totalLimit, double totalSpent, double pct}) summarize(
    List<BudgetCategoryItem> items,
  ) {
    final totalLimit = items.fold(0.0, (s, e) => s + e.limit);
    final totalSpent = items.fold(0.0, (s, e) => s + spentForCategory(e));
    final pct = totalLimit > 0 ? (totalSpent / totalLimit) * 100.0 : 0.0;
    return (totalLimit: totalLimit, totalSpent: totalSpent, pct: pct);
  }
}

class PersonalBudgetScreen extends StatefulWidget {
  const PersonalBudgetScreen({super.key});

  @override
  State<PersonalBudgetScreen> createState() => _PersonalBudgetScreenState();
}

class _PersonalBudgetScreenState extends State<PersonalBudgetScreen> {
  List<BudgetCategoryItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBudgets();
  }

  Future<void> _loadBudgets() async {
    final list = await PersonalBudgetStore.load();
    if (mounted) {
      setState(() {
        _items = list;
        _loading = false;
      });
    }
  }

  Future<void> _saveAndRefresh() async {
    await PersonalBudgetStore.save(_items);
    if (mounted) setState(() {});
  }

  Future<void> _openAddOrEditDialog({BudgetCategoryItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final limitCtrl = TextEditingController(
      text: existing != null ? existing.limit.toStringAsFixed(0) : '',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          existing == null ? 'নতুন বাজেট তৈরি করুন' : 'বাজেট এডিট করুন',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'খাতের নাম (যেমন: খাবার, যাতায়াত, শপিং)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: limitCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'মাসিক বাজেট (৳)',
                prefixText: '৳ ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () {
              final nm = nameCtrl.text.trim();
              final lim = double.tryParse(limitCtrl.text.trim()) ?? 0;
              if (nm.isEmpty || lim <= 0) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('সংরক্ষণ করুন'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final nm = nameCtrl.text.trim();
      final lim = double.tryParse(limitCtrl.text.trim()) ?? 0;
      if (existing == null) {
        _items.add(
          BudgetCategoryItem(
            id: 'b_${DateTime.now().millisecondsSinceEpoch}',
            name: nm,
            limit: lim,
          ),
        );
      } else {
        final idx = _items.indexWhere((e) => e.id == existing.id);
        if (idx != -1) {
          _items[idx] = BudgetCategoryItem(
            id: existing.id,
            name: nm,
            limit: lim,
            manualSpent: existing.manualSpent,
          );
        }
      }
      await _saveAndRefresh();
    }
    nameCtrl.dispose();
    limitCtrl.dispose();
  }

  Future<void> _openQuickSpendDialog(BudgetCategoryItem item) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          '${item.name} — খরচ যোগ করুন',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'খরচের পরিমাণ (৳)',
                prefixText: '৳ ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(
                labelText: 'বিবরণ (ঐচ্ছিক)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () {
              if ((double.tryParse(amtCtrl.text.trim()) ?? 0) <= 0) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('খরচ যুক্ত করুন'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
      final note = noteCtrl.text.trim();
      final saved = await PartnerFinanceService.addExpense(
        title: item.name,
        amount: amt,
        accountType: 'cash',
        note: note.isEmpty ? '${item.name} (বাজেট খরচ)' : '${item.name}: $note',
      );
      if (!saved) {
        // Offline/local fallback so personal budget still reflects the entry
        final idx = _items.indexWhere((e) => e.id == item.id);
        if (idx != -1) {
          _items[idx] = BudgetCategoryItem(
            id: item.id,
            name: item.name,
            limit: item.limit,
            manualSpent: item.manualSpent + amt,
          );
          await PersonalBudgetStore.save(_items);
        }
      }
      if (mounted) setState(() {});
    }
    amtCtrl.dispose();
    noteCtrl.dispose();
  }

  Color _progressColor(double pct) {
    if (pct >= 95) return PartnerTheme.dangerRose;
    if (pct >= 75) return PartnerTheme.warningAmber;
    return PartnerTheme.primaryEmerald;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final summary = PersonalBudgetStore.summarize(_items);
    final remaining = (summary.totalLimit - summary.totalSpent);
    final pctClamped = summary.pct.clamp(0.0, 100.0);
    final statusCol = _progressColor(summary.pct);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ব্যক্তিগত বাজেট বিবরণী',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'বাজেট রিপোর্ট',
            icon: const Icon(
              Icons.assessment_rounded,
              color: PartnerTheme.primaryBlue,
              size: 22,
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PersonalBudgetReportScreen(items: _items),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => _openAddOrEditDialog(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              'নতুন বাজেট',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              children: [
                // ── Overall Monthly Budget Summary Card ────────────────────
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0A3D7A), Color(0xFF0057FF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x280057FF),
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
                          const Text(
                            'এই মাসের মোট বাজেট',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${PartnerFinanceService.toBn(summary.pct.round())}% শেষ হয়েছে',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        PartnerFinanceService.formatTaka(summary.totalLimit),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: pctClamped / 100.0,
                          minHeight: 8,
                          backgroundColor: Colors.white24,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            summary.pct >= 95
                                ? const Color(0xFFFDA4AF)
                                : const Color(0xFF6EE7B7),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'মোট খরচ হয়েছে',
                                  style: TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(summary.totalSpent),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 28, color: Colors.white24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  remaining >= 0 ? 'বাকি আছে' : 'অতিরিক্ত খরচ',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PartnerFinanceService.formatTaka(remaining.abs()),
                                  style: TextStyle(
                                    color: remaining >= 0
                                        ? const Color(0xFF6EE7B7)
                                        : const Color(0xFFFDA4AF),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'খাত অনুযায়ী বাজেট ও খরচ',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${PartnerFinanceService.toBn(_items.length)}টি খাত',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: mutedCol,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (_items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Center(
                      child: Text(
                        'কোনো বাজেট খাত তৈরি করা হয়নি। উপরে "+ নতুন বাজেট" ট্যাপ করুন।',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: mutedCol),
                      ),
                    ),
                  )
                else
                  ..._items.map((item) {
                    final spent = PersonalBudgetStore.spentForCategory(item);
                    final rem = item.limit - spent;
                    final pct = item.limit > 0 ? (spent / item.limit) * 100.0 : 0.0;
                    final col = _progressColor(pct);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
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
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: col.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${PartnerFinanceService.toBn(pct.round())}% শেষ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: col,
                                  ),
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded, size: 19),
                                onSelected: (v) async {
                                  if (v == 'spend') {
                                    await _openQuickSpendDialog(item);
                                  } else if (v == 'edit') {
                                    await _openAddOrEditDialog(existing: item);
                                  } else if (v == 'delete') {
                                    _items.removeWhere((e) => e.id == item.id);
                                    await _saveAndRefresh();
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'spend',
                                    child: Text('খরচ যোগ করুন'),
                                  ),
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('বাজেট এডিট করুন'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      'মুছে ফেলুন',
                                      style: TextStyle(color: PartnerTheme.dangerRose),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (pct / 100.0).clamp(0.0, 1.0),
                              minHeight: 7,
                              backgroundColor: borderCol,
                              valueColor: AlwaysStoppedAnimation<Color>(col),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'বাজেট: ${PartnerFinanceService.formatTaka(item.limit)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: mutedCol,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'খরচ: ${PartnerFinanceService.formatTaka(spent)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: statusCol == PartnerTheme.dangerRose ? col : PartnerTheme.primaryBlue,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                rem >= 0
                                    ? 'বাকি: ${PartnerFinanceService.formatTaka(rem)}'
                                    : 'বেশি: ${PartnerFinanceService.formatTaka(rem.abs())}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: rem >= 0
                                      ? PartnerTheme.primaryEmerald
                                      : PartnerTheme.dangerRose,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _openQuickSpendDialog(item),
                              icon: const Icon(Icons.add_circle_outline_rounded, size: 15),
                              label: const Text(
                                'খরচ যোগ করুন',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                minimumSize: const Size(0, 30),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddOrEditDialog(),
        backgroundColor: PartnerTheme.primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'নতুন বাজেট',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FULL-PAGE MONTHLY BUDGET REPORT (মোট আয়-ব্যয়, সার্চ, ভয়েস, ক্যাটাগরি ফিল্টার, PDF/Excel)
// ─────────────────────────────────────────────────────────────────────────────
class PersonalBudgetReportScreen extends StatefulWidget {
  final List<BudgetCategoryItem> items;

  const PersonalBudgetReportScreen({super.key, required this.items});

  @override
  State<PersonalBudgetReportScreen> createState() =>
      _PersonalBudgetReportScreenState();
}

class _PersonalBudgetReportScreenState
    extends State<PersonalBudgetReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _searchQuery = '';
  String _selectedCategory = 'সব';

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ভয়েস সার্চ চালু করা যায়নি — মাইক্রোফোন অনুমতি যাচাই করুন'),
          ),
        );
        return;
      }
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          localeId: 'bn_BD',
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _searchQuery = res.recognizedWords;
            _searchCtrl.text = res.recognizedWords;
            _searchCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _searchCtrl.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  void _openCategoryFilterSheet(List<String> categories) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ক্যাটাগরি ফিল্টার নির্বাচন করুন',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((c) {
                final sel = c == _selectedCategory;
                return ChoiceChip(
                  label: Text(c),
                  selected: sel,
                  selectedColor: PartnerTheme.primaryBlue,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : null,
                  ),
                  onSelected: (_) {
                    setState(() => _selectedCategory = c);
                    Navigator.pop(ctx);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export(
    List<BudgetCategoryItem> list, {
    required double totalIncome,
    required double totalExpense,
    required bool isExcel,
  }) async {
    final rows = list.map((item) {
      final spent = PersonalBudgetStore.spentForCategory(item);
      final rem = item.limit - spent;
      final pct = item.limit > 0 ? (spent / item.limit) * 100 : 0.0;
      return [
        item.name,
        PartnerFinanceService.formatTaka(item.limit),
        PartnerFinanceService.formatTaka(spent),
        PartnerFinanceService.formatTaka(rem),
        '${PartnerFinanceService.toBn(pct.round())}%',
      ];
    }).toList();
    final sub =
        'মোট আয়: ${PartnerFinanceService.formatTaka(totalIncome)} • মোট ব্যয়: ${PartnerFinanceService.formatTaka(totalExpense)}';
    try {
      if (isExcel) {
        await ReportExport.shareExcel(
          title: 'মাসিক বাজেট ও আয়-ব্যয় রিপোর্ট',
          subtitle: sub,
          headers: const ['খাত', 'মাসিক বাজেট', 'মোট খরচ', 'অবশিষ্ট', 'ব্যবহার %'],
          rows: rows,
        );
      } else {
        await ReportExport.sharePdf(
          title: 'মাসিক বাজেট ও আয়-ব্যয় রিপোর্ট',
          subtitle: sub,
          headers: const ['খাত', 'মাসিক বাজেট', 'মোট খরচ', 'অবশিষ্ট', 'ব্যবহার %'],
          rows: rows,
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

    final now = DateTime.now();
    double totalIncome = 0;
    double totalExpense = 0;
    for (final t in PartnerFinanceService.transactions) {
      if (t.timestamp.year != now.year || t.timestamp.month != now.month) {
        continue;
      }
      if (t.type == TransactionType.cashIn) {
        totalIncome += t.amount;
      } else {
        totalExpense += t.amount;
      }
    }

    final categories = <String>['সব', ...widget.items.map((e) => e.name)];
    final q = _searchQuery.trim().toLowerCase();
    final filtered = widget.items.where((item) {
      if (_selectedCategory != 'সব' && item.name != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty && !item.name.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    final summary = PersonalBudgetStore.summarize(filtered);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'মাসিক বাজেট রিপোর্ট',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF ডাউনলোড',
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
            onPressed: () => _export(
              filtered,
              totalIncome: totalIncome,
              totalExpense: totalExpense,
              isExcel: false,
            ),
          ),
          IconButton(
            tooltip: 'Excel ডাউনলোড',
            icon: const Icon(Icons.table_chart_outlined, size: 20),
            onPressed: () => _export(
              filtered,
              totalIncome: totalIncome,
              totalExpense: totalExpense,
              isExcel: true,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Column(
              children: [
                // Search Bar + Voice Icon + Category Filter Button
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'বাজেট খাত খুঁজুন...',
                          hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_searchQuery.isNotEmpty)
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 17),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                              IconButton(
                                tooltip: 'ভয়েস সার্চ',
                                icon: Icon(
                                  _isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 20,
                                  color: _isListening
                                      ? PartnerTheme.dangerRose
                                      : PartnerTheme.primaryBlue,
                                ),
                                onPressed: _toggleVoiceSearch,
                              ),
                            ],
                          ),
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
                    InkWell(
                      onTap: () => _openCategoryFilterSheet(categories),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 46,
                        width: 46,
                        decoration: BoxDecoration(
                          color: _selectedCategory != 'সব'
                              ? PartnerTheme.primaryBlue
                              : cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _selectedCategory != 'সব'
                                ? PartnerTheme.primaryBlue
                                : borderCol,
                          ),
                        ),
                        child: Icon(
                          Icons.filter_list_rounded,
                          size: 21,
                          color: _selectedCategory != 'সব'
                              ? Colors.white
                              : PartnerTheme.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Total Income & Total Expense Summary Row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: isDark
                              ? PartnerTheme.primaryEmerald.withValues(alpha: 0.14)
                              : const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: PartnerTheme.primaryEmerald
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'মোট আয় (এই মাস)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              PartnerFinanceService.formatTaka(totalIncome),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: isDark
                              ? PartnerTheme.dangerRose.withValues(alpha: 0.14)
                              : const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color:
                                PartnerTheme.dangerRose.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'মোট ব্যয় (এই মাস)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: PartnerTheme.dangerRose,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              PartnerFinanceService.formatTaka(totalExpense),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: PartnerTheme.dangerRose,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'মোট বাজেট: ${PartnerFinanceService.formatTaka(summary.totalLimit)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'ব্যবহৃত: ${PartnerFinanceService.toBn(summary.pct.round())}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PartnerTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'কোনো বাজেট খাত পাওয়া যায়নি',
                      style: TextStyle(fontSize: 13, color: mutedCol),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final item = filtered[i];
                      final spent = PersonalBudgetStore.spentForCategory(item);
                      final rem = item.limit - spent;
                      final pct =
                          item.limit > 0 ? (spent / item.limit) * 100.0 : 0.0;
                      final barCol = pct >= 95
                          ? PartnerTheme.dangerRose
                          : (pct >= 75
                              ? PartnerTheme.warningAmber
                              : PartnerTheme.primaryEmerald);
                      return Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${PartnerFinanceService.toBn(pct.round())}% শেষ',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: barCol,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (pct / 100.0).clamp(0.0, 1.0),
                                minHeight: 7,
                                backgroundColor: barCol.withValues(alpha: 0.14),
                                valueColor: AlwaysStoppedAnimation<Color>(barCol),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'বাজেট: ${PartnerFinanceService.formatTaka(item.limit)}',
                                  style: TextStyle(fontSize: 11, color: mutedCol),
                                ),
                                Text(
                                  'খরচ: ${PartnerFinanceService.formatTaka(spent)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.dangerRose,
                                  ),
                                ),
                                Text(
                                  'বাকি: ${PartnerFinanceService.formatTaka(rem)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PartnerTheme.primaryEmerald,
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
