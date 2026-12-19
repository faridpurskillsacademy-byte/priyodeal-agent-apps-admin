import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/size_stock.dart';

/// Full interactive page for adding a new product (used in both Supplier Purchase & Inventory).
/// Matches the clean 2-column card design with Product Photo, Searchable Category Picker (+ Add New),
/// Unit Picker, Stock & Outlet, Alert Stock, Buy/Sell Price, Decimal Toggle, Product Type, Barcode,
/// and Optional Toggles (Delivery Charge, Discount, Online Listing).
class AddSupplierProductScreen extends StatefulWidget {
  final String title;
  final String buttonLabel;

  const AddSupplierProductScreen({
    super.key,
    this.title = 'নতুন পণ্য',
    this.buttonLabel = 'পণ্য সেভ করুন',
  });

  @override
  State<AddSupplierProductScreen> createState() =>
      _AddSupplierProductScreenState();
}

class _AddSupplierProductScreenState extends State<AddSupplierProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _alertStockCtrl = TextEditingController(text: '5');
  final _buyCtrl = TextEditingController();
  final _sellCtrl = TextEditingController();
  final _deliveryChargeCtrl = TextEditingController(text: '60');
  final _discountCtrl = TextEditingController(text: '0');
  final _onlineDescCtrl = TextEditingController();
  // Per-business extra fields (shown per business-category features).
  final _expiryCtrl = TextEditingController();
  final _batchCtrl = TextEditingController();
  final _sizeCtrl = TextEditingController();
  // Garments size-wise quantities (M / L / XL / XXL).
  final _sizeStockCtrls = sizeStockControllers(const {});
  final _colorCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _shadeCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  Set<String> get _features => AuthService.cachedAccount?.features ?? const {};
  bool _hasFeature(List<String> keys) =>
      _features.isEmpty || keys.any(_features.contains);

  String _unit = 'কেজি (KG)';
  String _category = 'নিত্যপণ্য';
  String _selectedOutlet = PartnerFinanceService.activeOutletName;
  String _productType = 'নিয়মিত পণ্য';
  bool _allowDecimal = false;
  bool _enableDeliveryCharge = false;
  bool _enableDiscount = false;
  bool _addToOnline = false;
  bool _barcodeLocked = false;
  String? _imagePath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Auto-assign ONE permanent barcode/QR code for this product (never changes accidentally)
    final ts = DateTime.now().millisecondsSinceEpoch.toString();
    _barcodeCtrl.text = '894${ts.substring(ts.length - 10)}';
  }

  static const Color _navyPrimary = Color(0xFF0A3D7A);

  static const List<String> _productTypes = ['নিয়মিত পণ্য', 'প্রিমিয়াম পণ্য'];

  static const List<String> _units = [
    'কেজি (KG)',
    'গ্রাম (g)',
    'মিলিগ্রাম (mg)',
    'মণ',
    'কুইন্টাল',
    'টন',
    'লিটার (L)',
    'মিলিলিটার (ml)',
    'পিস (Pcs)',
    'জোড়া (Pair)',
    'হালি',
    'ডজন',
    'প্যাকেট',
    'বক্স',
    'কার্টন',
    'বস্তা',
    'বোতল',
    'জার',
    'ক্যান',
    'টিউব',
    'পাউচ',
    'পাতা (Strip)',
    'সেট',
    'রোল',
    'বান্ডিল',
    'মিটার (m)',
    'সেন্টিমিটার (cm)',
    'গজ',
    'ফুট (ft)',
    'ইঞ্চি (in)',
    'বর্গফুট (sq.ft)',
  ];

  static const List<String> _defaultCategories = [
    'নিত্যপণ্য',
    'চাল ও ডাল',
    'তেল ও ঘি',
    'মশলা',
    'আটা ও চিনি',
    'সবজি ও ফল',
    'মাছ ও মাংস',
    'দুগ্ধজাত',
    'পানীয়',
    'ইলেকট্রনিক্স',
    'পোশাক ও বস্ত্র',
    'অন্যান্য',
  ];

  List<String> get _categories => [
    ...{...PartnerFinanceService.categories, ..._defaultCategories},
  ];

  List<String> get _outlets => [
    ...{
      PartnerFinanceService.activeOutletName,
      ...PartnerFinanceService.outlets.map((o) => o.name),
    },
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _barcodeCtrl.dispose();
    _qtyCtrl.dispose();
    _alertStockCtrl.dispose();
    _buyCtrl.dispose();
    _sellCtrl.dispose();
    _deliveryChargeCtrl.dispose();
    _discountCtrl.dispose();
    _onlineDescCtrl.dispose();
    _expiryCtrl.dispose();
    _batchCtrl.dispose();
    _sizeCtrl.dispose();
    disposeSizeStockControllers(_sizeStockCtrls);
    _colorCtrl.dispose();
    _brandCtrl.dispose();
    _shadeCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  // ── Image Picker ──────────────────────────────────────────────────────────
  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
      );
      if (file != null && mounted) {
        setState(() => _imagePath = file.path);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('ছবি নেওয়া যায়নি')));
      }
    }
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? const Color(0xFF1A2640) : Colors.white;
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6EBF4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'পণ্যের ছবি যুক্ত করুন',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _photoOptionBtn(
                      ctx: ctx,
                      icon: Icons.camera_alt_rounded,
                      label: 'ছবি তুলুন',
                      sub: 'ক্যামেরা চালু করুন',
                      color: PartnerTheme.primaryBlue,
                      onTap: () {
                        Navigator.pop(ctx);
                        _pickImage(ImageSource.camera);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _photoOptionBtn(
                      ctx: ctx,
                      icon: Icons.photo_library_rounded,
                      label: 'গ্যালারি',
                      sub: 'ফোনের ছবি বাছুন',
                      color: PartnerTheme.primaryEmerald,
                      onTap: () {
                        Navigator.pop(ctx);
                        _pickImage(ImageSource.gallery);
                      },
                    ),
                  ),
                ],
              ),
              if (_imagePath != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() => _imagePath = null);
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: PartnerTheme.dangerRose,
                      size: 18,
                    ),
                    label: const Text(
                      'ছবি মুছে ফেলুন',
                      style: TextStyle(
                        color: PartnerTheme.dangerRose,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _photoOptionBtn({
    required BuildContext ctx,
    required IconData icon,
    required String label,
    required String sub,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: TextStyle(
                fontSize: 11,
                color: isDark
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Searchable Category Picker + Add New Category ─────────────────────────
  Future<void> _openCategoryPicker() async {
    final searchCtrl = TextEditingController();
    String query = '';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final bg = isDark ? const Color(0xFF111C33) : Colors.white;
          final borderCol = isDark
              ? const Color(0xFF23304A)
              : const Color(0xFFE6EBF4);
          final mutedCol = isDark
              ? const Color(0xFF94A3B8)
              : const Color(0xFF64748B);

          final allCats = _categories;
          final qLow = query.trim().toLowerCase();
          final filtered = qLow.isEmpty
              ? allCats
              : [
                  ...allCats.where((c) => c.toLowerCase().startsWith(qLow)),
                  ...allCats.where(
                    (c) =>
                        !c.toLowerCase().startsWith(qLow) &&
                        c.toLowerCase().contains(qLow),
                  ),
                ];
          final exactExists = allCats.any((c) => c.toLowerCase() == qLow);

          Future<void> addAndSelect(String newName) async {
            final trimmed = newName.trim();
            if (trimmed.isEmpty) return;
            if (!PartnerFinanceService.categories.contains(trimmed)) {
              PartnerFinanceService.categories.insert(0, trimmed);
              await PartnerFinanceService.save();
            }
            if (mounted) setState(() => _category = trimmed);
            if (ctx.mounted) Navigator.pop(ctx);
          }

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ক্যাটাগরি নির্বাচন করুন',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final created = await _addNewCategoryDialog(
                          initialName: query.trim(),
                        );
                        if (created != null && ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text(
                        'নতুন ক্যাটাগরি',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _navyPrimary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: searchCtrl,
                  autofocus: true,
                  onChanged: (v) => setSheetState(() => query = v),
                  decoration: InputDecoration(
                    hintText: 'ক্যাটাগরি খুঁজুন বা নতুন নাম লিখুন...',
                    hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: _navyPrimary,
                    ),
                    suffixIcon: query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              searchCtrl.clear();
                              setSheetState(() => query = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFF3F6FB),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (query.trim().isNotEmpty && !exactExists) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => addAndSelect(query),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryEmerald.withValues(
                          alpha: 0.1,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: PartnerTheme.primaryEmerald.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.add_circle_rounded,
                            size: 20,
                            color: PartnerTheme.primaryEmerald,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '"${query.trim()}" নতুন ক্যাটাগরি হিসেবে যুক্ত করুন',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: borderCol),
                    itemBuilder: (_, i) {
                      final cat = filtered[i];
                      final selected = cat == _category;
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.category_outlined,
                          size: 19,
                          color: selected ? _navyPrimary : mutedCol,
                        ),
                        title: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: selected
                                ? FontWeight.w900
                                : FontWeight.w600,
                            color: selected ? _navyPrimary : null,
                          ),
                        ),
                        trailing: selected
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: _navyPrimary,
                                size: 20,
                              )
                            : null,
                        onTap: () {
                          setState(() => _category = cat);
                          Navigator.pop(ctx);
                        },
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

  Future<String?> _addNewCategoryDialog({String initialName = ''}) async {
    final ctrl = TextEditingController(text: initialName);
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'নতুন ক্যাটাগরি যোগ করুন',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'ক্যাটাগরির নাম',
            hintText: 'যেমন: কসমেটিকস, বেকারি',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('বাতিল'),
          ),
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
      if (!PartnerFinanceService.categories.contains(created)) {
        PartnerFinanceService.categories.insert(0, created);
        await PartnerFinanceService.save();
      }
      if (mounted) setState(() => _category = created);
      return created;
    }
    return null;
  }

  // ── Unit Picker Sheet (All Measurement Units + Search) ───────────────────
  Future<void> _openUnitPicker() async {
    String unitQuery = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final bg = isDark ? const Color(0xFF111C33) : Colors.white;
          final borderCol = isDark
              ? const Color(0xFF23304A)
              : const Color(0xFFE6EBF4);
          final mutedCol = isDark
              ? const Color(0xFF94A3B8)
              : const Color(0xFF64748B);
          final qLow = unitQuery.trim().toLowerCase();
          final filtered = qLow.isEmpty
              ? _units
              : _units.where((u) => u.toLowerCase().contains(qLow)).toList();

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.65,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ইউনিট / পরিমাপের একক',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  onChanged: (v) => setSheetState(() => unitQuery = v),
                  decoration: InputDecoration(
                    hintText: 'ইউনিট খুঁজুন (যেমন: কেজি, লিটার, পিস, ডজন)...',
                    hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: _navyPrimary,
                    ),
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFF3F6FB),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: filtered.map((u) {
                        final selected = u == _unit;
                        return ChoiceChip(
                          label: Text(
                            u,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: selected ? Colors.white : null,
                            ),
                          ),
                          selected: selected,
                          selectedColor: _navyPrimary,
                          onSelected: (_) {
                            setState(() => _unit = u);
                            Navigator.pop(ctx);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Lock & Save Permanent Barcode / QR Code ──────────────────────────────
  void _savePermanentBarcode() {
    if (_barcodeCtrl.text.trim().isEmpty) {
      final ts = DateTime.now().millisecondsSinceEpoch.toString();
      _barcodeCtrl.text = '894${ts.substring(ts.length - 10)}';
    }
    setState(() => _barcodeLocked = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'বারকোড পণ্যের সাথে সেভ হবে — আলাদা বারকোড API এখনো আসেনি (API pending)',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  Future<void> _scanBarcodeDialog() async {
    final scanCtrl = TextEditingController(text: _barcodeCtrl.text);
    final scanned = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.qr_code_scanner_rounded, color: _navyPrimary),
            SizedBox(width: 8),
            Text(
              'বারকোড স্ক্যান করুন',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: TextField(
          controller: scanCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'স্ক্যানকৃত বা ম্যানুয়াল বারকোড',
            hintText: 'যেমন: 8941234567890',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = scanCtrl.text.trim();
              if (val.isNotEmpty) {
                Navigator.pop(ctx, val);
              } else {
                final ts = DateTime.now().millisecondsSinceEpoch.toString();
                Navigator.pop(ctx, '894${ts.substring(ts.length - 10)}');
              }
            },
            child: const Text('সংযুক্ত করুন ✓'),
          ),
        ],
      ),
    );
    if (scanned != null && scanned.isNotEmpty && mounted) {
      setState(() => _barcodeCtrl.text = scanned);
    }
  }

  // ── Save ──────────────────────────────────────────────────────────────────
  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final n = _nameCtrl.text.trim();
    final q = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    // Garments: size-wise quantities win; total stock = sum of sizes.
    final sizeStock = _hasFeature(['size'])
        ? sizeStockFromControllers(_sizeStockCtrls)
        : const <String, double>{};
    final sizeTotal = sizeStock.values.fold(0.0, (sum, v) => sum + v);
    final b = double.tryParse(_buyCtrl.text.trim()) ?? 0;
    final s = double.tryParse(_sellCtrl.text.trim()) ?? 0;
    final alertQty = double.tryParse(_alertStockCtrl.text.trim()) ?? 5;

    setState(() => _saving = true);
    final key = 'new_${DateTime.now().millisecondsSinceEpoch}';
    final entry = <String, dynamic>{
      'key': key,
      'name': n,
      'unit': _unit,
      'category': _category,
      'productType': _productType,
      'outlet': _selectedOutlet,
      'buyPrice': b,
      'sellPrice': s > 0 ? s : (b * 1.15).roundToDouble(),
      'qty': sizeTotal > 0 ? sizeTotal : (q > 0 ? q : 1.0),
      'minAlertStock': alertQty,
      'allowDecimal': _allowDecimal,
      if (_enableDeliveryCharge)
        'deliveryCharge': double.tryParse(_deliveryChargeCtrl.text.trim()) ?? 0,
      if (_enableDiscount)
        'discount': double.tryParse(_discountCtrl.text.trim()) ?? 0,
      if (_addToOnline) 'onlineListed': true,
      if (_addToOnline && _onlineDescCtrl.text.trim().isNotEmpty)
        'onlineDescription': _onlineDescCtrl.text.trim(),
      if (_barcodeCtrl.text.trim().isNotEmpty) 'sku': _barcodeCtrl.text.trim(),
      'extra': {
        if (_expiryCtrl.text.trim().isNotEmpty)
          'expiry_date': _expiryCtrl.text.trim(),
        if (_batchCtrl.text.trim().isNotEmpty)
          'batch_no': _batchCtrl.text.trim(),
        if (_sizeCtrl.text.trim().isNotEmpty) 'size': _sizeCtrl.text.trim(),
        if (sizeTotal > 0) 'size_stock': sizeStock,
        if (_colorCtrl.text.trim().isNotEmpty) 'color': _colorCtrl.text.trim(),
        if (_brandCtrl.text.trim().isNotEmpty) 'brand': _brandCtrl.text.trim(),
        if (_shadeCtrl.text.trim().isNotEmpty) 'shade': _shadeCtrl.text.trim(),
        if (_weightCtrl.text.trim().isNotEmpty)
          'weight': _weightCtrl.text.trim(),
        if (_barcodeCtrl.text.trim().isNotEmpty)
          'barcode': _barcodeCtrl.text.trim(),
      },
      if (_imagePath != null) 'imageAsset': _imagePath,
    };
    Navigator.of(context).pop(entry);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final surfaceBg = isDark
        ? const Color(0xFF0D1526)
        : const Color(0xFFF4F6FA);
    final softFill = isDark ? const Color(0xFF1A253B) : const Color(0xFFF2F4F8);
    final borderCol = isDark
        ? const Color(0xFF25324B)
        : const Color(0xFFE3E8F0);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final numFormatters = _allowDecimal
        ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
        : [FilteringTextInputFormatter.digitsOnly];

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton(
              onPressed: _saving ? null : _save,
              child: const Text(
                'যোগ',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: _navyPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 34),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Compact Product Photo Strip ─────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.14 : 0.03,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: InkWell(
                  onTap: _showPhotoOptions,
                  borderRadius: BorderRadius.circular(14),
                  child: Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: softFill,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _imagePath != null
                                ? _navyPrimary
                                : borderCol,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _imagePath != null
                            ? Image.file(
                                File(_imagePath!),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.add_a_photo_rounded,
                                  color: _navyPrimary,
                                  size: 24,
                                ),
                              )
                            : const Icon(
                                Icons.add_a_photo_rounded,
                                color: _navyPrimary,
                                size: 24,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _imagePath != null
                                  ? 'পণ্যের ছবি যুক্ত হয়েছে'
                                  : 'ছবি যুক্ত করুন',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'ক্যামেরা বা গ্যালারি থেকে পণ্যের ছবি বাছুন',
                              style: TextStyle(fontSize: 11, color: mutedCol),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _navyPrimary.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _imagePath != null ? 'পরিবর্তন' : 'ছবি দিন',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _navyPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── CARD 1: Product Name + Category & Unit (2-Col) + Type & Barcode ──
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.14 : 0.03,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Product Name *
                    TextFormField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'পণ্যের নাম *',
                        prefixIcon: const Icon(
                          Icons.shopping_bag_outlined,
                          size: 20,
                          color: _navyPrimary,
                        ),
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF152035)
                            : Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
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
                          borderSide: const BorderSide(
                            color: _navyPrimary,
                            width: 1.5,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: PartnerTheme.dangerRose,
                            width: 1.4,
                          ),
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'আবশ্যক' : null,
                    ),
                    const SizedBox(height: 12),

                    // Side-by-side Category * & Unit * (Exact Screenshot Style)
                    Row(
                      children: [
                        Expanded(
                          child: _pickerBox(
                            label: 'ক্যাটাগরি',
                            requiredField: true,
                            value: _category,
                            trailingIcon: Icons.tune_rounded,
                            fillCol: softFill,
                            borderCol: borderCol,
                            mutedCol: mutedCol,
                            onTap: _openCategoryPicker,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _pickerBox(
                            label: 'ইউনিট',
                            requiredField: true,
                            value: _unit,
                            trailingIcon: Icons.chevron_right_rounded,
                            fillCol: softFill,
                            borderCol: borderCol,
                            mutedCol: mutedCol,
                            onTap: _openUnitPicker,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Product Type (নিয়মিত পণ্য / প্রিমিয়াম পণ্য)
                    DropdownButtonFormField<String>(
                      initialValue: _productType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'পণ্যের মান / ধরণ',
                        filled: true,
                        fillColor: softFill,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: _productTypes
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(
                                t,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _productType = v ?? 'নিয়মিত পণ্য'),
                    ),
                    const SizedBox(height: 12),

                    // Permanent Barcode / QR Code Display + Lock/Save Button (Never regenerates randomly)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: softFill,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _barcodeLocked
                              ? PartnerTheme.primaryEmerald.withValues(
                                  alpha: 0.5,
                                )
                              : borderCol,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color:
                                  (_barcodeLocked
                                          ? PartnerTheme.primaryEmerald
                                          : _navyPrimary)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.qr_code_2_rounded,
                              size: 22,
                              color: _barcodeLocked
                                  ? PartnerTheme.primaryEmerald
                                  : _navyPrimary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _barcodeLocked
                                      ? 'স্থায়ী বারকোড / QR (সংরক্ষিত)'
                                      : 'স্থায়ী বারকোড / QR কোড',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: _barcodeLocked
                                        ? PartnerTheme.primaryEmerald
                                        : mutedCol,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _barcodeCtrl.text,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!_barcodeLocked)
                            IconButton(
                              tooltip: 'স্ক্যান করুন',
                              onPressed: _scanBarcodeDialog,
                              icon: const Icon(
                                Icons.qr_code_scanner_rounded,
                                size: 19,
                                color: _navyPrimary,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ElevatedButton(
                            onPressed: _barcodeLocked
                                ? null
                                : _savePermanentBarcode,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _barcodeLocked
                                  ? PartnerTheme.primaryEmerald
                                  : _navyPrimary,
                              disabledBackgroundColor: PartnerTheme
                                  .primaryEmerald
                                  .withValues(alpha: 0.16),
                              disabledForegroundColor:
                                  PartnerTheme.primaryEmerald,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 34),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              _barcodeLocked ? 'সেভড ✓' : 'সেভ করুন',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ── Per-business fields (category features) ──
              if (_hasFeature(['expiry', 'expiry_date']) ||
                  _hasFeature(['batch', 'batch_no']) ||
                  _hasFeature(['size']) ||
                  _hasFeature(['color']) ||
                  _hasFeature(['brand']) ||
                  _hasFeature(['shade']) ||
                  _hasFeature(['weight'])) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      if (_hasFeature(['brand']))
                        _extraField(_brandCtrl, 'ব্র্যান্ড', softFill),
                      if (_hasFeature(['expiry', 'expiry_date']))
                        _extraField(
                          _expiryCtrl,
                          'মেয়াদ শেষের তারিখ (YYYY-MM-DD)',
                          softFill,
                        ),
                      if (_hasFeature(['batch', 'batch_no']))
                        _extraField(_batchCtrl, 'ব্যাচ নম্বর', softFill),
                      if (_hasFeature(['size'])) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SizeStockFields(
                            controllers: _sizeStockCtrls,
                            fillColor: softFill,
                            onChanged: () {
                              // Stock field shows the auto total.
                              final total = sizeStockFromControllers(
                                _sizeStockCtrls,
                              ).values.fold(0.0, (sum, v) => sum + v);
                              setState(() {
                                if (total > 0) {
                                  _qtyCtrl.text = total.toStringAsFixed(0);
                                }
                              });
                            },
                          ),
                        ),
                        _extraField(_sizeCtrl, 'সাইজ', softFill),
                      ],
                      if (_hasFeature(['color']))
                        _extraField(_colorCtrl, 'রঙ', softFill),
                      if (_hasFeature(['shade']))
                        _extraField(_shadeCtrl, 'শেড', softFill),
                      if (_hasFeature(['weight']))
                        _extraField(_weightCtrl, 'ওজন', softFill),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ── CARD 2: Stock + Outlet, Alert Stock, Buy & Sell Price, Decimal Radio ──
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.14 : 0.03,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Stock (<unit>) + Outlet Selector (2-Column)
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _qtyCtrl,
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: _allowDecimal,
                            ),
                            inputFormatters: numFormatters,
                            decoration: InputDecoration(
                              hintText: 'স্টক ($_unit)',
                              hintStyle: TextStyle(
                                fontSize: 13.5,
                                color: mutedCol,
                              ),
                              filled: true,
                              fillColor: softFill,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _outlets.contains(_selectedOutlet)
                                ? _selectedOutlet
                                : _outlets.first,
                            isExpanded: true,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: softFill,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            items: _outlets
                                .map(
                                  (o) => DropdownMenuItem(
                                    value: o,
                                    child: Text(
                                      o,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null)
                                setState(() => _selectedOutlet = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Alert Stock Quantity (<unit>)
                    TextFormField(
                      controller: _alertStockCtrl,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: _allowDecimal,
                      ),
                      inputFormatters: numFormatters,
                      decoration: InputDecoration(
                        hintText: 'অ্যালার্ট স্টক পরিমাণ ($_unit)',
                        hintStyle: TextStyle(fontSize: 13.5, color: mutedCol),
                        filled: true,
                        fillColor: softFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Side-by-side Buy Price * & Sell Price * (Exact Screenshot Style)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _buyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              hintText: 'ক্রয় মূল্য *',
                              hintStyle: TextStyle(
                                fontSize: 13.5,
                                color: mutedCol,
                              ),
                              prefixText: '৳  ',
                              prefixStyle: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                              filled: true,
                              fillColor: softFill,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: borderCol),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: borderCol),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: PartnerTheme.dangerRose,
                                  width: 1.2,
                                ),
                              ),
                            ),
                            validator: (v) {
                              final d = double.tryParse(v?.trim() ?? '');
                              if (d == null || d <= 0) return 'আবশ্যক';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _sellCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              hintText: 'বিক্রয় মূল্য *',
                              hintStyle: TextStyle(
                                fontSize: 13.5,
                                color: mutedCol,
                              ),
                              prefixText: '৳  ',
                              prefixStyle: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                              filled: true,
                              fillColor: softFill,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: borderCol),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: borderCol),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: PartnerTheme.dangerRose,
                                  width: 1.2,
                                ),
                              ),
                            ),
                            validator: (v) {
                              final d = double.tryParse(v?.trim() ?? '');
                              if (d == null || d <= 0) return 'আবশ্যক';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Decimal Quantity Toggle (দশমিক পরিমাণ চালু করুন: হ্যাঁ / না)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: softFill,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderCol),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.format_list_numbered_rounded,
                            size: 18,
                            color: mutedCol,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'দশমিক পরিমাণ চালু করুন',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _radioOption(
                            label: 'হ্যাঁ',
                            selected: _allowDecimal,
                            onTap: () => setState(() => _allowDecimal = true),
                          ),
                          const SizedBox(width: 12),
                          _radioOption(
                            label: 'না',
                            selected: !_allowDecimal,
                            onTap: () => setState(() => _allowDecimal = false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ── CARD 3: Optional Toggles (Delivery Charge, Discount, Online Listing) ──
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color:
                        (_enableDeliveryCharge ||
                            _enableDiscount ||
                            _addToOnline)
                        ? _navyPrimary.withValues(alpha: 0.45)
                        : borderCol,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.14 : 0.03,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      SwitchListTile(
                        dense: true,
                        title: const Text(
                          'ডেলিভারি চার্জ',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: _enableDeliveryCharge,
                        onChanged: (v) =>
                            setState(() => _enableDeliveryCharge = v),
                      ),
                      if (_enableDeliveryCharge) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          child: TextFormField(
                            controller: _deliveryChargeCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'ডেলিভারি চার্জ (৳)',
                              prefixText: '৳ ',
                              filled: true,
                              fillColor: softFill,
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                      Divider(height: 1, color: borderCol),
                      SwitchListTile(
                        dense: true,
                        title: const Text(
                          'ডিসকাউন্ট',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: _enableDiscount,
                        onChanged: (v) => setState(() => _enableDiscount = v),
                      ),
                      if (_enableDiscount) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          child: TextFormField(
                            controller: _discountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'ডিসকাউন্ট (৳)',
                              prefixText: '৳ ',
                              filled: true,
                              fillColor: softFill,
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                      Divider(height: 1, color: borderCol),
                      SwitchListTile(
                        dense: true,
                        title: const Text(
                          'অনলাইনে যুক্ত করুন',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          'চালু করলে পণ্যটি অনলাইন শপে দেখানো হবে',
                          style: TextStyle(fontSize: 11, color: mutedCol),
                        ),
                        value: _addToOnline,
                        onChanged: (v) => setState(() => _addToOnline = v),
                      ),
                      if (_addToOnline) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          child: TextFormField(
                            controller: _onlineDescCtrl,
                            maxLines: 4,
                            minLines: 2,
                            decoration: InputDecoration(
                              labelText: 'বিস্তারিত পণ্যের বিবরণ',
                              hintText: 'পণ্যের গুণমান, সাইজ, ব্যবহারবিধি ও বিস্তারিত লিখুন...',
                              alignLabelWithHint: true,
                              filled: true,
                              fillColor: softFill,
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // ── Bottom Deep Navy Save Button (Exact Screenshot Style) ───
              ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _navyPrimary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  widget.buttonLabel,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _extraField(TextEditingController ctrl, String label, Color softFill) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: ctrl,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: softFill,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _pickerBox({
    required String label,
    required bool requiredField,
    required String value,
    required IconData trailingIcon,
    required Color fillCol,
    required Color borderCol,
    required Color mutedCol,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 10, 10),
        decoration: BoxDecoration(
          color: fillCol,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderCol),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: mutedCol,
                        ),
                      ),
                      if (requiredField)
                        const Text(
                          ' *',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: PartnerTheme.dangerRose,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(trailingIcon, size: 19, color: _navyPrimary),
          ],
        ),
      ),
    );
  }

  Widget _radioOption({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? _navyPrimary : const Color(0xFF64748B),
                  width: 2,
                ),
              ),
              padding: const EdgeInsets.all(3),
              child: selected
                  ? const DecoratedBox(
                      decoration: BoxDecoration(
                        color: _navyPrimary,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
