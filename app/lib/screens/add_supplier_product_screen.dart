import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/size_stock.dart';
import 'dena_pawna_screen.dart';
import 'supplier_catalog_screen.dart';

/// Full interactive page for adding a new product (used in both Supplier Purchase & Inventory).
/// Matches the clean 2-column card design with Product Photo, Searchable Category Picker (+ Add New),
/// Unit Picker, Stock & Outlet, Alert Stock, Buy/Sell Price, Decimal Toggle, Product Type, Barcode,
/// and Optional Toggles (Delivery Charge, Discount, Online Listing).
class AddSupplierProductScreen extends StatefulWidget {
  final String title;
  final String buttonLabel;
  final BusinessProduct? editingProduct;
  final String? initialSupplierId;
  final String? initialSupplierName;

  const AddSupplierProductScreen({
    super.key,
    this.title = 'নতুন পণ্য',
    this.buttonLabel = 'পণ্য সেভ করুন',
    this.editingProduct,
    this.initialSupplierId,
    this.initialSupplierName,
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
  Map<String, TextEditingController> _sizeStockCtrls = sizeStockControllers(
    const {},
  );
  String _selectedCommissionLabel = 'নিত্যপণ্য / মুদি (৫%)';
  double _onlineCommissionPct = 5.0;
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
  String _selectedSupplierId = '';
  String _selectedSupplierName = '';
  final bool _allowDecimal = false;
  bool _enableDeliveryCharge = false;
  bool _enableDiscount = false;
  bool _addToOnline = false;
  bool _barcodeLocked = false;
  String? _imagePath;
  Uint8List? _imageBytes;
  final List<String?> _extraImagePaths = [null, null, null];
  final List<Uint8List?> _extraImageBytes = [null, null, null];
  String? _videoPath;
  final List<String> _customSizes = [];
  bool _saving = false;

  Future<void> _pickExtraImage(int slotIndex) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'অতিরিক্ত ছবি ${PartnerFinanceService.toBn(slotIndex + 1)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: PartnerTheme.primaryBlue,
                ),
                title: const Text('গ্যালারি থেকে ছবি বাছাই করুন'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: PartnerTheme.primaryEmerald,
                ),
                title: const Text('ক্যামেরা দিয়ে ছবি তুলুন'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              if (_extraImagePaths[slotIndex] != null)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: PartnerTheme.dangerRose,
                  ),
                  title: const Text(
                    'ছবি সরান',
                    style: TextStyle(color: PartnerTheme.dangerRose),
                  ),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      setState(() {
        _extraImagePaths[slotIndex] = null;
        _extraImageBytes[slotIndex] = null;
      });
      return;
    }
    try {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 80,
      );
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          _extraImagePaths[slotIndex] = picked.path;
          _extraImageBytes[slotIndex] = bytes;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ছবি নেওয়া যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
  }

  Future<void> _pickProductVideo() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'পণ্যের ভিডিও যুক্ত করুন (সর্বোচ্চ ২০ সেকেন্ড)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(
                  Icons.video_library_outlined,
                  color: PartnerTheme.primaryBlue,
                ),
                title: const Text(
                  'গ্যালারি থেকে ভিডিও নিন (সর্বোচ্চ ২০ সেকেন্ড)',
                ),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.videocam_outlined,
                  color: PartnerTheme.primaryEmerald,
                ),
                title: const Text(
                  'ক্যামেরা দিয়ে ভিডিও রেকর্ড করুন (২০ সেকেন্ড)',
                ),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              if (_videoPath != null)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: PartnerTheme.dangerRose,
                  ),
                  title: const Text(
                    'ভিডিও সরান',
                    style: TextStyle(color: PartnerTheme.dangerRose),
                  ),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      setState(() => _videoPath = null);
      return;
    }
    try {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final picker = ImagePicker();
      final picked = await picker.pickVideo(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxDuration: const Duration(seconds: 20),
      );
      if (picked != null && mounted) {
        setState(() => _videoPath = picked.path);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('২০ সেকেন্ডের পণ্য ভিডিও যুক্ত হয়েছে ✓'),
            backgroundColor: PartnerTheme.primaryEmerald,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ভিডিও নেওয়া যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    final edit = widget.editingProduct;
    if (edit != null) {
      _nameCtrl.text = edit.name;
      _barcodeCtrl.text = edit.sku.isNotEmpty
          ? edit.sku
          : '894${DateTime.now().millisecondsSinceEpoch.toString().substring(3)}';
      _qtyCtrl.text = edit.stock == edit.stock.roundToDouble()
          ? edit.stock.toInt().toString()
          : edit.stock.toString();
      _buyCtrl.text = edit.buyPrice.toStringAsFixed(0);
      _sellCtrl.text = edit.sellPrice.toStringAsFixed(0);
      if (edit.unit.isNotEmpty) _unit = edit.unit;
      if (edit.category.isNotEmpty) _category = edit.category;
      _expiryCtrl.text = edit.expiryDate;
      _batchCtrl.text = edit.batchNo;
      _sizeCtrl.text = edit.size;
      if (edit.sizeStock.isNotEmpty) {
        _sizeStockCtrls = sizeStockControllers(
          Map<String, double>.from(edit.sizeStock),
        );
      }
      _colorCtrl.text = edit.color;
      _brandCtrl.text = edit.brand;
      _shadeCtrl.text = edit.shade;
      _weightCtrl.text = edit.weight;
      if (!kIsWeb &&
          edit.imageAsset != null &&
          edit.imageAsset!.isNotEmpty &&
          !edit.imageAsset!.startsWith('http') &&
          !edit.imageAsset!.startsWith('assets/')) {
        try {
          if (File(edit.imageAsset!).existsSync()) {
            _imagePath = edit.imageAsset;
          }
        } catch (_) {}
      }
    } else {
      // Auto-assign ONE permanent barcode/QR code for this product (never changes accidentally)
      final ts = DateTime.now().millisecondsSinceEpoch.toString();
      _barcodeCtrl.text = '894${ts.substring(ts.length - 10)}';
    }
    _initSupplier();
  }

  Future<void> _initSupplier() async {
    final suppliers = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .toList();
    String sId = (widget.initialSupplierId ?? '').trim();
    String sName = (widget.initialSupplierName ?? '').trim();
    final edit = widget.editingProduct;
    if (sId.isEmpty && edit != null) {
      if (edit.supplierId.isNotEmpty) {
        sId = edit.supplierId;
        sName = edit.supplierName;
      } else {
        final idMap = await SupplierProductStore.loadAllProductSupplierIds();
        final nameMap = await SupplierProductStore.loadAllProductSuppliers();
        final idKey = 'id:${edit.id.trim()}';
        final nameKey = 'name:${edit.name.trim().toLowerCase()}';
        sId = idMap[idKey] ?? idMap[nameKey] ?? '';
        sName = nameMap[idKey] ?? nameMap[nameKey] ?? edit.supplierName;
      }
    }
    if (sId.isNotEmpty) {
      final matched = suppliers.where((s) => s.id == sId).firstOrNull;
      if (matched != null) {
        sName = matched.name;
      } else {
        sId = '';
      }
    }
    if (sId.isEmpty && sName.isNotEmpty) {
      final matchedByName = suppliers
          .where(
            (s) => s.name.trim().toLowerCase() == sName.trim().toLowerCase(),
          )
          .firstOrNull;
      if (matchedByName != null) {
        sId = matchedByName.id;
        sName = matchedByName.name;
      }
    }
    if (!mounted) return;
    if (sId.isNotEmpty || sName.isNotEmpty) {
      setState(() {
        _selectedSupplierId = sId;
        _selectedSupplierName = sName;
      });
    }
  }

  Future<void> _addQuickSupplier() async {
    final beforeIds = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .map((p) => p.id)
        .toSet();
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AddMemberScreen(initialType: 'supplier'),
      ),
    );
    if (saved != true || !mounted) return;
    final latest = PartnerFinanceService.parties
        .where((p) => p.type == 'supplier')
        .toList();
    if (latest.isNotEmpty) {
      final added =
          latest.where((p) => !beforeIds.contains(p.id)).firstOrNull ??
          latest.first;
      setState(() {
        _selectedSupplierId = added.id;
        _selectedSupplierName = added.name;
      });
    }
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
    'গার্মেন্টস',
    'পোশাক ও বস্ত্র',
    'বেবি শপ',
    'কসমেটিকস',
    'ওষুধ ও ফার্মেসি',
    'অন্যান্য',
  ];

  static const List<(String, double)> _commissionPresets = [
    ('নিত্যপণ্য / মুদি (৫%)', 5.0),
    ('চাল, ডাল, তেল ও খাদ্য (৫%)', 5.0),
    ('ওষুধ ও ফার্মেসি (৫%)', 5.0),
    ('অন্যান্য পণ্য (৭%)', 7.0),
    ('ইলেকট্রনিক্স ও গ্যাজেট (৮%)', 8.0),
    ('বেবি শপ ও বাচ্চাদের পণ্য (৮%)', 8.0),
    ('গার্মেন্টস ও পোশাক (১০%)', 10.0),
    ('কসমেটিকস ও বিউটি (১২%)', 12.0),
  ];

  bool get _isBabyCategory {
    final c = _category.trim().toLowerCase();
    return c.contains('বেবি') ||
        c.contains('বাচ্চা') ||
        c.contains('শিশু') ||
        c.contains('কিডস') ||
        c.contains('baby') ||
        c.contains('kid');
  }

  bool get _isGarmentCategory {
    final c = _category.trim().toLowerCase();
    return c.contains('গার্মেন্ট') ||
        c.contains('পোশাক') ||
        c.contains('বস্ত্র') ||
        c.contains('কাপড়') ||
        c.contains('ফ্যাশন') ||
        c.contains('শার্ট') ||
        c.contains('প্যান্ট') ||
        c.contains('শাড়ি') ||
        c.contains('garment') ||
        c.contains('fashion') ||
        c.contains('cloth');
  }

  bool get _showDynamicSizeStock => _isGarmentCategory || _isBabyCategory;

  List<String> get _activeSizeKeys {
    final base = _isBabyCategory
        ? const ['০-১ বছর', '১-২ বছর', '২-৩ বছর', '৩-৪ বছর', '৪-৫ বছর']
        : garmentSizes;
    return [...base, ..._customSizes.where((s) => !base.contains(s))];
  }

  Future<void> _addCustomSizeDialog() async {
    final ctrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'নতুন সাইজ যুক্ত করুন',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: _isBabyCategory ? 'যেমন: ৫-৬ বছর' : 'যেমন: 3XL বা ৪২',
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
              final v = ctrl.text.trim();
              if (v.isNotEmpty) Navigator.pop(ctx, v);
            },
            child: const Text('যুক্ত করুন'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (added != null && added.isNotEmpty && mounted) {
      setState(() {
        if (!_customSizes.contains(added)) {
          _customSizes.add(added);
        }
        _sizeStockCtrls.putIfAbsent(added, () => TextEditingController());
      });
    }
  }

  double _defaultCommissionForCategory(String category) {
    final c = category.trim().toLowerCase();
    if (c.contains('কসমেটিক') ||
        c.contains('বিউটি') ||
        c.contains('cosmetic')) {
      return 12.0;
    }
    if (c.contains('গার্মেন্ট') ||
        c.contains('পোশাক') ||
        c.contains('বস্ত্র') ||
        c.contains('ফ্যাশন') ||
        c.contains('garment')) {
      return 10.0;
    }
    if (c.contains('বেবি') ||
        c.contains('বাচ্চা') ||
        c.contains('শিশু') ||
        c.contains('ইলেকট্র') ||
        c.contains('মোবাইল') ||
        c.contains('baby') ||
        c.contains('electronic')) {
      return 8.0;
    }
    if (c.contains('নিত্যপণ্য') ||
        c.contains('চাল') ||
        c.contains('ডাল') ||
        c.contains('তেল') ||
        c.contains('মশলা') ||
        c.contains('আটা') ||
        c.contains('সবজি') ||
        c.contains('মাছ') ||
        c.contains('দুগ্ধ') ||
        c.contains('পানীয়') ||
        c.contains('ওষুধ') ||
        c.contains('ফার্মেসি')) {
      return 5.0;
    }
    return 7.0;
  }

  List<String> _unitsForCategory(String category) {
    final c = category.trim().toLowerCase();
    if (c.contains('বেবি') ||
        c.contains('বাচ্চা') ||
        c.contains('শিশু') ||
        c.contains('কিডস') ||
        c.contains('baby') ||
        c.contains('kid')) {
      return const ['পিস (Pcs)', 'সেট', 'জোড়া (Pair)', 'প্যাকেট', 'বক্স'];
    }
    if (c.contains('গার্মেন্ট') ||
        c.contains('পোশাক') ||
        c.contains('বস্ত্র') ||
        c.contains('কাপড়') ||
        c.contains('ফ্যাশন') ||
        c.contains('শার্ট') ||
        c.contains('প্যান্ট') ||
        c.contains('শাড়ি') ||
        c.contains('garment') ||
        c.contains('fashion') ||
        c.contains('cloth')) {
      return const [
        'পিস (Pcs)',
        'সেট',
        'জোড়া (Pair)',
        'ডজন',
        'গজ',
        'মিটার (m)',
      ];
    }
    if (c.contains('ইলেকট্র') ||
        c.contains('মোবাইল') ||
        c.contains('গ্যাজেট') ||
        c.contains('কম্পিউটার') ||
        c.contains('electronic') ||
        c.contains('electric')) {
      return const [
        'পিস (Pcs)',
        'সেট',
        'বক্স',
        'জোড়া (Pair)',
        'প্যাকেট',
        'মিটার (m)',
        'ফুট (ft)',
        'রোল',
        'কার্টন',
      ];
    }
    if (c.contains('তেল') ||
        c.contains('ঘি') ||
        c.contains('পানীয়') ||
        c.contains('পানীয়') ||
        c.contains('দুগ্ধ') ||
        c.contains('দুধ') ||
        c.contains('জুস') ||
        c.contains('oil') ||
        c.contains('drink')) {
      return const [
        'লিটার (L)',
        'মিলিলিটার (ml)',
        'বোতল',
        'জার',
        'ক্যান',
        'প্যাকেট',
        'পাউচ',
        'কার্টন',
        'কেজি (KG)',
        'গ্রাম (g)',
      ];
    }
    if (c.contains('ওষুধ') ||
        c.contains('ঔষধ') ||
        c.contains('ফার্মেসি') ||
        c.contains('মেডিকেল') ||
        c.contains('medicine') ||
        c.contains('pharmacy')) {
      return const [
        'পাতা (Strip)',
        'পিস (Pcs)',
        'বক্স',
        'বোতল',
        'টিউব',
        'মিলিগ্রাম (mg)',
        'মিলিলিটার (ml)',
        'প্যাকেট',
      ];
    }
    if (c.contains('কসমেটিক') ||
        c.contains('বিউটি') ||
        c.contains('স্কিন') ||
        c.contains('cosmetic') ||
        c.contains('beauty')) {
      return const [
        'পিস (Pcs)',
        'বোতল',
        'টিউব',
        'জার',
        'প্যাকেট',
        'বক্স',
        'সেট',
        'মিলিলিটার (ml)',
        'গ্রাম (g)',
      ];
    }
    if (c.contains('নিত্যপণ্য') ||
        c.contains('চাল') ||
        c.contains('ডাল') ||
        c.contains('মশলা') ||
        c.contains('আটা') ||
        c.contains('চিনি') ||
        c.contains('সবজি') ||
        c.contains('ফল') ||
        c.contains('মাছ') ||
        c.contains('মাংস') ||
        c.contains('মুদি')) {
      return const [
        'কেজি (KG)',
        'গ্রাম (g)',
        'প্যাকেট',
        'পিস (Pcs)',
        'হালি',
        'ডজন',
        'বস্তা',
        'মণ',
        'লিটার (L)',
        'বোতল',
        'কার্টন',
      ];
    }
    return const [
      'পিস (Pcs)',
      'প্যাকেট',
      'বক্স',
      'সেট',
      'জোড়া (Pair)',
      'কেজি (KG)',
      'গ্রাম (g)',
      'লিটার (L)',
      'ডজন',
      'কার্টন',
    ];
  }

  void _applyCategorySelection(String cat) {
    final wasBaby = _isBabyCategory;
    final allowedUnits = _unitsForCategory(cat);
    final newCommission = _defaultCommissionForCategory(cat);
    final matchedPreset = _commissionPresets
        .where((e) => e.$2 == newCommission)
        .firstOrNull;
    setState(() {
      _category = cat;
      if (!allowedUnits.contains(_unit)) {
        _unit = allowedUnits.first;
      }
      _onlineCommissionPct = newCommission;
      if (matchedPreset != null) {
        _selectedCommissionLabel = matchedPreset.$1;
      }
      final nowBaby = _isBabyCategory;
      if (wasBaby != nowBaby) {
        disposeSizeStockControllers(_sizeStockCtrls);
        _sizeStockCtrls = sizeStockControllers(
          const {},
          sizes: nowBaby ? babyAgeSizes : garmentSizes,
        );
      }
    });
  }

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
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
      );
      if (file != null && mounted) {
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        setState(() {
          _imagePath = file.path;
          _imageBytes = bytes;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ছবি নেওয়া যায়নি: $e'),
            backgroundColor: PartnerTheme.dangerRose,
          ),
        );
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
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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
                fontWeight: FontWeight.w600,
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
                          fontWeight: FontWeight.w700,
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
                          fontWeight: FontWeight.w600,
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
                                fontWeight: FontWeight.w600,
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
                                ? FontWeight.w700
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
                          _applyCategorySelection(cat);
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
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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
      if (mounted) _applyCategorySelection(created);
      return created;
    }
    return null;
  }

  // ── Unit Picker Sheet (Category-wise Smart Units + Optional All Units) ──
  Future<void> _openUnitPicker() async {
    String unitQuery = '';
    bool showAllUnits = false;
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
          final baseUnits = showAllUnits
              ? _units
              : _unitsForCategory(_category);
          final qLow = unitQuery.trim().toLowerCase();
          final filtered = qLow.isEmpty
              ? baseUnits
              : baseUnits.where((u) => u.toLowerCase().contains(qLow)).toList();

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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ইউনিট / পরিমাপের একক',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            showAllUnits
                                ? 'সকল ইউনিট দেখানো হচ্ছে'
                                : 'ক্যাটাগরি: $_category (প্রযোজ্য ইউনিট)',
                            style: TextStyle(fontSize: 11, color: mutedCol),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setSheetState(() => showAllUnits = !showAllUnits),
                      child: Text(
                        showAllUnits ? 'ক্যাটাগরি অনুযায়ী' : 'সব ইউনিট',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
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
                              fontWeight: FontWeight.w600,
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
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSupplierId.trim().isEmpty ||
        _selectedSupplierName.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('অবশ্যই সাপ্লায়ারের নাম নির্বাচন করুন!'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
      return;
    }
    final n = _nameCtrl.text.trim();
    final q = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    // Garments: size-wise quantities win; total stock = sum of sizes.
    final sizeStock = _showDynamicSizeStock
        ? sizeStockFromControllers(_sizeStockCtrls, sizes: _activeSizeKeys)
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
      'supplierId': _selectedSupplierId,
      'supplierName': _selectedSupplierName,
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
      if (_addToOnline && _extraImagePaths.any((p) => p != null))
        'extraImages': _extraImagePaths.whereType<String>().toList(),
      if (_addToOnline && _videoPath != null) 'videoPath': _videoPath,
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
        if (_selectedSupplierId.isNotEmpty) 'supplier_id': _selectedSupplierId,
        if (_selectedSupplierName.isNotEmpty)
          'supplier_name': _selectedSupplierName,
        if (_addToOnline && _extraImagePaths.any((p) => p != null))
          'extra_images': _extraImagePaths.whereType<String>().toList(),
        if (_addToOnline && _videoPath != null) 'video_path': _videoPath,
      },
      if (_imagePath != null) 'imageAsset': _imagePath,
    };
    final qtyVal = sizeTotal > 0 ? sizeTotal : (q > 0 ? q : 1.0);
    final sellVal = s > 0 ? s : (b * 1.15).roundToDouble();
    await SupplierProductStore.setProductSupplier(
      productId: widget.editingProduct?.id,
      productName: n,
      supplierId: _selectedSupplierId,
      supplierName: _selectedSupplierName,
    );
    if (!mounted) return;
    final now = DateTime.now();
    final voucherId =
        'PRD-${now.millisecondsSinceEpoch.toString().substring(7)}';
    final totalStockVal = b * qtyVal;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.receipt_long_rounded,
              color: PartnerTheme.primaryBlue,
              size: 46,
            ),
            const SizedBox(height: 8),
            Text(
              (widget.editingProduct != null ||
                      widget.title.contains('আপডেট') ||
                      widget.title.contains('এডিট'))
                  ? 'পণ্য আপডেট ভাউচার'
                  : 'নতুন পণ্য সংযোজন ভাউচার',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'ভাউচার আইডি: $voucherId',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
            const Divider(height: 20),
            _voucherRow('পণ্যের নাম', n),
            _voucherRow('সাপ্লায়ার', _selectedSupplierName),
            _voucherRow('ক্যাটাগরি', _category),
            _voucherRow(
              'স্টক পরিমাণ',
              '${PartnerFinanceService.toBn(qtyVal)} $_unit',
            ),
            _voucherRow('ক্রয়মূল্য', PartnerFinanceService.formatTaka(b)),
            _voucherRow(
              'বিক্রয়মূল্য',
              PartnerFinanceService.formatTaka(sellVal),
            ),
            _voucherRow(
              'মোট স্টক মূল্য',
              PartnerFinanceService.formatTaka(totalStockVal),
            ),
          ],
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await ReportExport.sharePdf(
                        title: 'পণ্য স্টক ভাউচার ($voucherId)',
                        subtitle:
                            '${PartnerFinanceService.activeOutletName} • $n',
                        headers: const ['বিবরণ', 'তথ্য'],
                        rows: [
                          ['ভাউচার আইডি', voucherId],
                          ['পণ্যের নাম', n],
                          ['সাপ্লায়ার', _selectedSupplierName],
                          ['ক্যাটাগরি', _category],
                          [
                            'পরিমাণ',
                            '${PartnerFinanceService.toBn(qtyVal)} $_unit',
                          ],
                          ['ক্রয়মূল্য', PartnerFinanceService.formatTaka(b)],
                          [
                            'বিক্রয়মূল্য',
                            PartnerFinanceService.formatTaka(sellVal),
                          ],
                          [
                            'মোট মূল্য',
                            PartnerFinanceService.formatTaka(totalStockVal),
                          ],
                        ],
                      );
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                  label: const Text('PDF', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(
                      text:
                          'পণ্য ভাউচার ($voucherId)\nপণ্য: $n\nসাপ্লায়ার: $_selectedSupplierName\nক্যাটাগরি: $_category\nস্টক: ${PartnerFinanceService.toBn(qtyVal)} $_unit\nক্রয়: ${PartnerFinanceService.formatTaka(b)} | বিক্রয়: ${PartnerFinanceService.formatTaka(sellVal)}\nমোট স্টক মূল্য: ${PartnerFinanceService.formatTaka(totalStockVal)}',
                      subject: 'পণ্য ভাউচার $voucherId',
                    ),
                  ),
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: const Text('শেয়ার', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ঠিক আছে'),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop(entry);
  }

  Widget _voucherRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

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
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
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
                  fontWeight: FontWeight.w700,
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
                        child: _imageBytes != null
                            ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                            : (_imagePath != null && !kIsWeb)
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
                                fontWeight: FontWeight.w600,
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
                            fontWeight: FontWeight.w600,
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

                    // Mandatory Supplier Selector * + Quick Add Supplier
                    Builder(
                      builder: (context) {
                        final suppliers = PartnerFinanceService.parties
                            .where((p) => p.type == 'supplier')
                            .toList();
                        final validId =
                            suppliers.any((s) => s.id == _selectedSupplierId)
                            ? _selectedSupplierId
                            : null;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                key: ValueKey(
                                  'prod_supp_${validId}_${suppliers.length}',
                                ),
                                initialValue: validId,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'সাপ্লায়ারের নাম *',
                                  hintText: suppliers.isEmpty
                                      ? 'ডানপাশের + থেকে সাপ্লায়ার যোগ করুন'
                                      : 'সাপ্লায়ার নির্বাচন করুন',
                                  prefixIcon: const Icon(
                                    Icons.local_shipping_outlined,
                                    size: 20,
                                    color: _navyPrimary,
                                  ),
                                  filled: true,
                                  fillColor: isDark
                                      ? const Color(0xFF152035)
                                      : Colors.white,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 13,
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
                                items: suppliers
                                    .map(
                                      (s) => DropdownMenuItem<String>(
                                        value: s.id,
                                        child: Text(
                                          s.name,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  final picked = suppliers
                                      .where((s) => s.id == val)
                                      .firstOrNull;
                                  setState(() {
                                    _selectedSupplierId = picked?.id ?? '';
                                    _selectedSupplierName = picked?.name ?? '';
                                  });
                                },
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                    ? 'সাপ্লায়ারের নাম আবশ্যক'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: 'নতুন সাপ্লায়ার যোগ করুন',
                              child: InkWell(
                                onTap: _addQuickSupplier,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: _navyPrimary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _navyPrimary.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.person_add_alt_1_rounded,
                                    size: 20,
                                    color: _navyPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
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
                                    fontWeight: FontWeight.w700,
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
                                fontWeight: FontWeight.w600,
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
                      if (_showDynamicSizeStock) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _isBabyCategory
                                      ? 'বয়স অনুযায়ী সাইজ (বেবি শপ)'
                                      : 'পোশাক ও বস্ত্রের সাইজ',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _addCustomSizeDialog,
                                icon: const Icon(
                                  Icons.add_circle_outline_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'নতুন সাইজ',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SizeStockFields(
                            controllers: {
                              for (final k in _activeSizeKeys)
                                k: _sizeStockCtrls.putIfAbsent(
                                  k,
                                  () => TextEditingController(),
                                ),
                            },
                            sizes: _activeSizeKeys,
                            title: _isBabyCategory
                                ? 'বয়স অনুযায়ী স্টক (বেবি শপ)'
                                : 'সাইজ অনুযায়ী স্টক',
                            fillColor: softFill,
                            onChanged: () {
                              // Stock field shows the auto total.
                              final total = sizeStockFromControllers(
                                _sizeStockCtrls,
                                sizes: _activeSizeKeys,
                              ).values.fold(0.0, (sum, v) => sum + v);
                              setState(() {
                                if (total > 0) {
                                  _qtyCtrl.text = total.toStringAsFixed(0);
                                }
                              });
                            },
                          ),
                        ),
                        _extraField(
                          _sizeCtrl,
                          _isBabyCategory ? 'বয়স / সাইজ নোট' : 'সাইজ',
                          softFill,
                        ),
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
                              if (v != null) {
                                setState(() => _selectedOutlet = v);
                              }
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
                                fontWeight: FontWeight.w700,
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
                            onChanged: (_) => setState(() {}),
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
                                fontWeight: FontWeight.w700,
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
                        // Single-Row Online Media: 3 Extra Photos + 20-Second Video Icon
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'অতিরিক্ত ছবি (৩টি) ও ভিডিও (২০ সেকেন্ড)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  for (int idx = 0; idx < 3; idx++) ...[
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => _pickExtraImage(idx),
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          height: 76,
                                          decoration: BoxDecoration(
                                            color: softFill,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color:
                                                  _extraImagePaths[idx] != null
                                                  ? PartnerTheme.primaryBlue
                                                  : borderCol,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child:
                                              (_extraImageBytes[idx] != null ||
                                                  (!kIsWeb &&
                                                      _extraImagePaths[idx] !=
                                                          null &&
                                                      File(
                                                        _extraImagePaths[idx]!,
                                                      ).existsSync()))
                                              ? Stack(
                                                  fit: StackFit.expand,
                                                  children: [
                                                    _extraImageBytes[idx] !=
                                                            null
                                                        ? Image.memory(
                                                            _extraImageBytes[idx]!,
                                                            fit: BoxFit.cover,
                                                          )
                                                        : Image.file(
                                                            File(
                                                              _extraImagePaths[idx]!,
                                                            ),
                                                            fit: BoxFit.cover,
                                                          ),
                                                    Positioned(
                                                      top: 3,
                                                      right: 3,
                                                      child: InkWell(
                                                        onTap: () => setState(() {
                                                          _extraImagePaths[idx] =
                                                              null;
                                                          _extraImageBytes[idx] =
                                                              null;
                                                        }),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets.all(
                                                                2,
                                                              ),
                                                          decoration:
                                                              const BoxDecoration(
                                                                color: Colors
                                                                    .black54,
                                                                shape: BoxShape
                                                                    .circle,
                                                              ),
                                                          child: const Icon(
                                                            Icons.close_rounded,
                                                            size: 12,
                                                            color: Colors.white,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                )
                                              : Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .add_photo_alternate_outlined,
                                                      size: 20,
                                                      color: PartnerTheme
                                                          .primaryBlue,
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      'ছবি ${PartnerFinanceService.toBn(idx + 1)}',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        color: mutedCol,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: InkWell(
                                      onTap: _pickProductVideo,
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        height: 76,
                                        decoration: BoxDecoration(
                                          color: _videoPath != null
                                              ? PartnerTheme.primaryEmerald
                                                    .withValues(alpha: 0.12)
                                              : softFill,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: _videoPath != null
                                                ? PartnerTheme.primaryEmerald
                                                : borderCol,
                                          ),
                                        ),
                                        child: Stack(
                                          children: [
                                            Center(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    _videoPath != null
                                                        ? Icons
                                                              .video_file_rounded
                                                        : Icons
                                                              .videocam_outlined,
                                                    size: 20,
                                                    color: _videoPath != null
                                                        ? PartnerTheme
                                                              .primaryEmerald
                                                        : PartnerTheme
                                                              .brandOrange,
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    _videoPath != null
                                                        ? 'ভিডিও ✓'
                                                        : 'ভিডিও ২০সে.',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: _videoPath != null
                                                          ? PartnerTheme
                                                                .primaryEmerald
                                                          : mutedCol,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (_videoPath != null)
                                              Positioned(
                                                top: 3,
                                                right: 3,
                                                child: InkWell(
                                                  onTap: () => setState(
                                                    () => _videoPath = null,
                                                  ),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(2),
                                                    decoration:
                                                        const BoxDecoration(
                                                          color: Colors.black54,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                    child: const Icon(
                                                      Icons.close_rounded,
                                                      size: 12,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue:
                                    _commissionPresets.any(
                                      (e) => e.$1 == _selectedCommissionLabel,
                                    )
                                    ? _selectedCommissionLabel
                                    : _commissionPresets.first.$1,
                                decoration: InputDecoration(
                                  labelText:
                                      'ক্যাটাগরি অনুযায়ী অনলাইন কমিশন (%)',
                                  filled: true,
                                  fillColor: softFill,
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                items: _commissionPresets
                                    .map(
                                      (e) => DropdownMenuItem<String>(
                                        value: e.$1,
                                        child: Text(
                                          e.$1,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    final hit = _commissionPresets
                                        .where((e) => e.$1 == v)
                                        .firstOrNull;
                                    setState(() {
                                      _selectedCommissionLabel = v;
                                      if (hit != null) {
                                        _onlineCommissionPct = hit.$2;
                                      }
                                    });
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              Builder(
                                builder: (_) {
                                  final sell =
                                      double.tryParse(_sellCtrl.text.trim()) ??
                                      0.0;
                                  final commAmt =
                                      sell * (_onlineCommissionPct / 100.0);
                                  final netReceivable = (sell - commAmt).clamp(
                                    0.0,
                                    double.infinity,
                                  );
                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: PartnerTheme.primaryBlue
                                          .withValues(alpha: 0.07),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: PartnerTheme.primaryBlue
                                            .withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'বিক্রয় মূল্য',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              PartnerFinanceService.formatTaka(
                                                sell,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'অনলাইন কমিশন (${PartnerFinanceService.toBn(_onlineCommissionPct.toInt())}%)',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: PartnerTheme.dangerRose,
                                              ),
                                            ),
                                            Text(
                                              '-${PartnerFinanceService.formatTaka(commAmt)}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: PartnerTheme.dangerRose,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const Divider(height: 12),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'আপনার নিট প্রাপ্য',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    PartnerTheme.primaryEmerald,
                                              ),
                                            ),
                                            Text(
                                              PartnerFinanceService.formatTaka(
                                                netReceivable,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    PartnerTheme.primaryEmerald,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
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
                    fontWeight: FontWeight.w600,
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
                            fontWeight: FontWeight.w600,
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
                      fontWeight: FontWeight.w600,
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
                fontWeight: selected ? FontWeight.w600 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
