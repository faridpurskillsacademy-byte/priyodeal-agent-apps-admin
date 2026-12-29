import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/business_category_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/business_category_dropdown.dart';

/// Full-page Branch & Outlet Management screen accessible from Profile Tab.
/// Allows switching active outlet, adding a new branch/outlet with its Business Category,
/// and editing existing branches with local persistence.
class OutletManagementScreen extends StatefulWidget {
  const OutletManagementScreen({super.key});

  @override
  State<OutletManagementScreen> createState() => _OutletManagementScreenState();
}

class _OutletManagementScreenState extends State<OutletManagementScreen> {
  static const String _outletsKey = 'business_outlets_v1';
  static const String _activeKey = 'business_active_outlet_v1';

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadOutlets();
  }

  Future<void> _loadOutlets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_outletsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = (jsonDecode(raw) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (decoded.isNotEmpty) {
          PartnerFinanceService.outlets = decoded
              .map(
                (m) => ShopOutlet(
                  id: '${m['id'] ?? ''}',
                  name: '${m['name'] ?? ''}',
                  location: '${m['location'] ?? ''}',
                  salesTotal: (m['salesTotal'] as num?)?.toDouble() ?? 0,
                  categoryId: (m['categoryId'] as num?)?.toInt(),
                  categoryName: '${m['categoryName'] ?? ''}',
                  phone: '${m['phone'] ?? ''}',
                ),
              )
              .where((o) => o.name.trim().isNotEmpty)
              .toList();
        }
      }
      if (PartnerFinanceService.outlets.isEmpty) {
        final acc = AuthService.cachedAccount;
        PartnerFinanceService.outlets = [
          ShopOutlet(
            id: 'main_outlet',
            name: PartnerFinanceService.activeOutletName,
            location: 'প্রধান শাখা',
            salesTotal: 0,
            categoryId: acc?.businessCategoryId,
            categoryName: acc?.businessCategoryName(bn: true) ?? '',
            phone: acc?.phone ?? '',
          ),
        ];
      }
      final savedActive = prefs.getString(_activeKey);
      if (savedActive != null &&
          savedActive.trim().isNotEmpty &&
          PartnerFinanceService.outlets.any((o) => o.name == savedActive)) {
        PartnerFinanceService.setActiveOutlet(savedActive);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _persistOutlets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = PartnerFinanceService.outlets
          .map(
            (o) => {
              'id': o.id,
              'name': o.name,
              'location': o.location,
              'salesTotal': o.salesTotal,
              'categoryId': o.categoryId,
              'categoryName': o.categoryName,
              'phone': o.phone,
            },
          )
          .toList();
      await prefs.setString(_outletsKey, jsonEncode(encoded));
      await prefs.setString(_activeKey, PartnerFinanceService.activeOutletName);
    } catch (_) {}
  }

  Future<void> _switchOutlet(ShopOutlet outlet) async {
    PartnerFinanceService.setActiveOutlet(outlet.name);
    await _persistOutlets();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${outlet.name}" সক্রিয় শাখা হিসেবে নির্বাচিত হয়েছে ✓'),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  Future<void> _addOrEditOutlet({int? editIndex}) async {
    final isEdit = editIndex != null;
    final existing = isEdit ? PartnerFinanceService.outlets[editIndex] : null;
    final result = await Navigator.of(context).push<ShopOutlet>(
      MaterialPageRoute(
        builder: (_) => _AddEditOutletPage(existing: existing),
      ),
    );
    if (result == null || !mounted) return;

    final wasActive =
        isEdit && existing!.name == PartnerFinanceService.activeOutletName;
    if (isEdit) {
      PartnerFinanceService.outlets[editIndex] = result;
      if (wasActive) {
        PartnerFinanceService.setActiveOutlet(result.name);
      }
    } else {
      PartnerFinanceService.outlets.add(result);
    }
    await _persistOutlets();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isEdit
              ? '"${result.name}" আপডেট হয়েছে ✓'
              : '"${result.name}" নতুন শাখা যুক্ত হয়েছে ✓',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final outlets = PartnerFinanceService.outlets;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'শাখা ও আউটলেট',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: outlets.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final outlet = outlets[i];
                final active =
                    outlet.name == PartnerFinanceService.activeOutletName;
                return Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: active ? PartnerTheme.primaryBlue : borderCol,
                      width: active ? 1.6 : 1,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _switchOutlet(outlet),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor:
                                (active ? PartnerTheme.primaryBlue : mutedCol)
                                    .withValues(alpha: 0.14),
                            child: Icon(
                              Icons.storefront_rounded,
                              color: active
                                  ? PartnerTheme.primaryBlue
                                  : mutedCol,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  outlet.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (outlet.categoryName.trim().isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PartnerTheme.primaryIndigo
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'ক্যাটাগরি: ${outlet.categoryName}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: PartnerTheme.primaryIndigo,
                                      ),
                                    ),
                                  ),
                                ],
                                if (outlet.location.trim().isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    outlet.location,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 3),
                                Text(
                                  active
                                      ? 'বর্তমানে চালু আছে'
                                      : 'চালু করতে ট্যাপ করুন',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: active
                                        ? PartnerTheme.primaryEmerald
                                        : mutedCol,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'এডিট',
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 19,
                              color: PartnerTheme.primaryBlue,
                            ),
                            onPressed: () => _addOrEditOutlet(editIndex: i),
                          ),
                          if (active)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: PartnerTheme.primaryBlue,
                              size: 22,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditOutlet(),
        backgroundColor: const Color(0xFF0A3D7A),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_business_rounded),
        label: const Text(
          'নতুন শাখা যোগ করুন',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _AddEditOutletPage extends StatefulWidget {
  final ShopOutlet? existing;

  const _AddEditOutletPage({this.existing});

  @override
  State<_AddEditOutletPage> createState() => _AddEditOutletPageState();
}

class _AddEditOutletPageState extends State<_AddEditOutletPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _locCtrl;
  late final TextEditingController _phoneCtrl;
  int? _categoryId;
  String _categoryName = '';

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _locCtrl = TextEditingController(text: widget.existing?.location ?? '');
    _phoneCtrl = TextEditingController(text: widget.existing?.phone ?? '');
    _categoryId = widget.existing?.categoryId;
    _categoryName = widget.existing?.categoryName ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final outlet = ShopOutlet(
      id: widget.existing?.id ?? 'outlet_${DateTime.now().millisecondsSinceEpoch}',
      name: _nameCtrl.text.trim(),
      location: _locCtrl.text.trim().isEmpty
          ? 'বাংলাদেশ'
          : _locCtrl.text.trim(),
      salesTotal: widget.existing?.salesTotal ?? 0,
      categoryId: _categoryId,
      categoryName: _categoryName,
      phone: _phoneCtrl.text.trim(),
    );
    Navigator.of(context).pop(outlet);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit ? 'শাখার তথ্য এডিট করুন' : 'নতুন শাখা / আউটলেট যোগ করুন',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'শাখা / দোকানের নাম *',
                      hintText: 'যেমন: ভাই ভাই স্টোর (উত্তরা শাখা)',
                      prefixIcon: const Icon(
                        Icons.storefront_outlined,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'শাখার নাম লিখুন'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  BusinessCategoryDropdown(
                    bn: true,
                    authStyle: true,
                    selectedId: _categoryId,
                    onChanged: (id) {
                      setState(() {
                        _categoryId = id;
                        if (id != null) {
                          final matched = BusinessCategoryService.cached
                              .where((c) => c.id == id)
                              .firstOrNull;
                          if (matched != null) {
                            _categoryName = matched.name(bn: true);
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _locCtrl,
                    decoration: InputDecoration(
                      labelText: 'ঠিকানা / লোকেশন',
                      hintText: 'যেমন: উত্তরা সেক্টর-১০, ঢাকা',
                      prefixIcon: const Icon(
                        Icons.location_on_outlined,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'শাখার ফোন নম্বর (ঐচ্ছিক)',
                      hintText: '01XXXXXXXXX',
                      prefixIcon: const Icon(
                        Icons.phone_android_rounded,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                    label: Text(
                      _isEdit ? 'শাখা আপডেট করুন' : 'নতুন শাখা সংরক্ষণ করুন',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
