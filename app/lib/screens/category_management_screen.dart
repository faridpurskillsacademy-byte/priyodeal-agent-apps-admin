import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// Full-page Income & Expense Category Management accessible from Profile Tab.
/// Toggling any category ON/OFF or adding custom categories persists in
/// SharedPreferences and syncs directly with Shop Expense & Income screens.
class CategoryManagementScreen extends StatefulWidget {
  const CategoryManagementScreen({super.key});

  static const String expenseCustomKey = 'expense_custom_categories_v1';
  static const String expenseDisabledKey = 'expense_disabled_categories_v1';
  static const String incomeCustomKey = 'income_custom_categories_v1';
  static const String incomeDisabledKey = 'income_disabled_categories_v1';

  static const List<String> defaultExpenseCategories = [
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

  static const List<String> defaultIncomeCategories = [
    'পণ্য বিক্রয় (নগদ)',
    'অনলাইন অর্ডার আয়',
    'বাকি আদায়',
    'পাইকারি বিক্রয়',
    'সার্ভিস চার্জ',
    'কমিশন আয়',
    'ক্যাশব্যাক / রিবেট',
    'অন্যান্য আয়',
  ];

  @override
  State<CategoryManagementScreen> createState() => _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final List<String> _customExpense = [];
  final Set<String> _disabledExpense = {};
  final List<String> _customIncome = [];
  final Set<String> _disabledIncome = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _persist() async {
    // Income/expense category settings have no API endpoint yet.
    ApiService.showNotice(ApiPendingException().message);
  }

  Future<void> _addCategoryDialog(bool isExpense) async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          isExpense ? 'নতুন ব্যয়ের ক্যাটাগরি যোগ করুন' : 'নতুন আয়ের ক্যাটাগরি যোগ করুন',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'ক্যাটাগরির নাম',
            hintText: isExpense ? 'যেমন: জেনারেটর তেল, চা-নাস্তা' : 'যেমন: ডেলিভারি আয়, সার্ভিস ফি',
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
            child: const Text('যুক্ত করুন'),
          ),
        ],
      ),
    );
    if (created != null && created.isNotEmpty && mounted) {
      setState(() {
        if (isExpense) {
          if (!_customExpense.contains(created) &&
              !CategoryManagementScreen.defaultExpenseCategories.contains(created)) {
            _customExpense.insert(0, created);
          }
          _disabledExpense.remove(created);
        } else {
          if (!_customIncome.contains(created) &&
              !CategoryManagementScreen.defaultIncomeCategories.contains(created)) {
            _customIncome.insert(0, created);
          }
          _disabledIncome.remove(created);
        }
      });
      await _persist();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isExpenseTab = _tabController.index == 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ক্যাটাগরি ম্যানেজমেন্ট', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tabController,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          tabs: const [
            Tab(text: 'আয়ের ক্যাটাগরি'),
            Tab(text: 'ব্যয়ের ক্যাটাগরি'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildList(
                  isExpense: false,
                  customList: _customIncome,
                  defaults: CategoryManagementScreen.defaultIncomeCategories,
                  disabledSet: _disabledIncome,
                  cardBg: cardBg,
                  borderCol: borderCol,
                  mutedCol: mutedCol,
                ),
                _buildList(
                  isExpense: true,
                  customList: _customExpense,
                  defaults: CategoryManagementScreen.defaultExpenseCategories,
                  disabledSet: _disabledExpense,
                  cardBg: cardBg,
                  borderCol: borderCol,
                  mutedCol: mutedCol,
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addCategoryDialog(isExpenseTab),
        backgroundColor: isExpenseTab ? PartnerTheme.dangerRose : PartnerTheme.primaryEmerald,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          isExpenseTab ? 'নতুন ব্যয় ক্যাটাগরি' : 'নতুন আয় ক্যাটাগরি',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _buildList({
    required bool isExpense,
    required List<String> customList,
    required List<String> defaults,
    required Set<String> disabledSet,
    required Color cardBg,
    required Color borderCol,
    required Color mutedCol,
  }) {
    final all = [...customList, ...defaults];
    final accent = isExpense ? PartnerTheme.dangerRose : PartnerTheme.primaryEmerald;
    final activeCount = all.where((c) => !disabledSet.contains(c)).length;

    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Icon(
                isExpense ? Icons.receipt_long_rounded : Icons.trending_up_rounded,
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isExpense
                      ? 'চালু থাকা ক্যাটাগরিগুলো খরচ যোগ করার সময় সরাসরি দেখা যাবে ($activeCount/${all.length})'
                      : 'চালু থাকা আয়ের ক্যাটাগরিগুলো হিসাব ও রিপোর্টে পাওয়া যাবে ($activeCount/${all.length})',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accent),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 88),
            itemCount: all.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final name = all[i];
              final isCustom = customList.contains(name);
              final enabled = !disabledSet.contains(name);

              return Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: enabled ? borderCol : borderCol.withValues(alpha: 0.5)),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 17,
                      backgroundColor: (enabled ? accent : mutedCol).withValues(alpha: 0.12),
                      child: Icon(
                        isExpense ? Icons.remove_circle_outline_rounded : Icons.add_circle_outline_rounded,
                        size: 18,
                        color: enabled ? accent : mutedCol,
                      ),
                    ),
                    title: Text(
                      name,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: enabled ? null : mutedCol,
                        decoration: enabled ? null : TextDecoration.lineThrough,
                      ),
                    ),
                    subtitle: Text(
                      enabled ? 'চালু আছে' : 'বন্ধ আছে',
                      style: TextStyle(fontSize: 11, color: enabled ? accent : mutedCol),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isCustom)
                          IconButton(
                            tooltip: 'মুছে ফেলুন',
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: PartnerTheme.dangerRose),
                            onPressed: () async {
                              setState(() {
                                customList.remove(name);
                                disabledSet.remove(name);
                              });
                              await _persist();
                            },
                          ),
                        Switch(
                          value: enabled,
                          activeThumbColor: accent,
                          onChanged: (v) async {
                            setState(() {
                              if (v) {
                                disabledSet.remove(name);
                              } else {
                                disabledSet.add(name);
                              }
                            });
                            await _persist();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
