import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../services/report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/barcode_painter.dart';
import 'barcode_scanner_screen.dart';

/// Dedicated Barcode Report screen accessible from Home Quick Actions.
/// Lists ALL products' permanent barcodes/QR codes in a clean printable sheet
/// with customizable sticker size, search, category filter, and PDF Save / Print.
class BarcodeReportScreen extends StatefulWidget {
  const BarcodeReportScreen({super.key});

  @override
  State<BarcodeReportScreen> createState() => _BarcodeReportScreenState();
}

class _BarcodeReportScreenState extends State<BarcodeReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _categoryFilter = 'সব';
  String _sheetPreset = 'A4 শীট (৩ কলাম)';
  final Set<String> _selectedIds = {};

  static const List<String> _presets = [
    'A4 শীট (৩ কলাম)',
    '৩৮×২৫ mm (ছোট স্টিকার)',
    '৫০×২৫ mm (মাঝারি)',
    '৫০×৩০ mm (বড়)',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<BusinessProduct> get _filteredProducts {
    final q = _searchQuery.trim().toLowerCase();
    return PartnerFinanceService.products.where((p) {
      final catOk = _categoryFilter == 'সব' || p.category == _categoryFilter;
      final qOk =
          q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
      return catOk && qOk;
    }).toList();
  }

  Future<void> _exportPdf(
    List<BusinessProduct> items, {
    required bool printNow,
  }) async {
    final target = _selectedIds.isEmpty
        ? items
        : items.where((p) => _selectedIds.contains(p.id)).toList();
    if (target.isEmpty) return;
    try {
      await ReportExport.sharePdf(
        title: 'বারকোড রিপোর্ট (${PartnerFinanceService.activeOutletName})',
        subtitle: 'সাইজ: $_sheetPreset • মোট পণ্য: ${target.length}টি',
        headers: const ['পণ্য', 'কোড/SKU', 'ক্যাটাগরি', 'মূল্য (৳)', 'স্টক'],
        rows: target
            .map(
              (p) => [
                p.name,
                p.sku,
                p.category,
                p.sellPrice.toStringAsFixed(2),
                '${p.stock}',
              ],
            )
            .toList(),
        filePrefix: 'priyodeal-barcode',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF তৈরি করা যায়নি: $e'),
          backgroundColor: PartnerTheme.dangerRose,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final cats = [
      'সব',
      ...{...PartnerFinanceService.products.map((p) => p.category)},
    ];
    if (!cats.contains(_categoryFilter)) _categoryFilter = 'সব';

    final items = _filteredProducts;
    final selectedCount = _selectedIds.isEmpty
        ? items.length
        : _selectedIds.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'বারকোড রিপোর্ট',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'বারকোড স্ক্যানার',
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Search + Category + Sheet Preset
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'পণ্যের নাম বা বারকোড খুঁজুন...',
                    hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: PartnerTheme.primaryBlue,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: cardBg,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderCol),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('br_cat_$_categoryFilter'),
                        initialValue: _categoryFilter,
                        isExpanded: true,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: cardBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                        items: cats
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(
                                  c,
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _categoryFilter = v ?? 'সব'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('br_preset_$_sheetPreset'),
                        initialValue: _sheetPreset,
                        isExpanded: true,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: cardBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                        ),
                        items: _presets
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s,
                                  style: const TextStyle(fontSize: 11.5),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _sheetPreset = v ?? _presets.first),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'মোট ${PartnerFinanceService.toBn(items.length)}টি পণ্যের স্থায়ী বারকোড',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: mutedCol,
                      ),
                    ),
                    if (_selectedIds.isNotEmpty)
                      InkWell(
                        onTap: () => setState(() => _selectedIds.clear()),
                        child: const Text(
                          'সব বাছাই মুছুন',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // All Product Barcodes Grid (Printable Label Cards)
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      'কোনো পণ্য পাওয়া যায়নি',
                      style: TextStyle(color: mutedCol),
                    ),
                  )
                : GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.18,
                        ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final p = items[i];
                      final isPicked = _selectedIds.contains(p.id);
                      return InkWell(
                        onTap: () {
                          setState(() {
                            if (isPicked) {
                              _selectedIds.remove(p.id);
                            } else {
                              _selectedIds.add(p.id);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isPicked
                                  ? PartnerTheme.primaryBlue
                                  : borderCol,
                              width: isPicked ? 1.6 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isPicked)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 15,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                ],
                              ),
                              // Clean Visual Barcode Bars
                              Container(
                                height: 42,
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: CustomPaint(
                                  painter: RealBarcodePainter(
                                    code: p.barcode.isNotEmpty
                                        ? p.barcode
                                        : p.sku,
                                  ),
                                ),
                              ),
                              Column(
                                children: [
                                  Text(
                                    p.sku,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.0,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    PartnerFinanceService.formatTaka(
                                      p.sellPrice,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: PartnerTheme.primaryBlue,
                                    ),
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

          // Pinned Bottom PDF Save & Print Action Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              14,
              10,
              14,
              MediaQuery.of(context).padding.bottom + 10,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(top: BorderSide(color: borderCol)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: items.isEmpty
                        ? null
                        : () => _exportPdf(items, printNow: false),
                    icon: const Icon(
                      Icons.picture_as_pdf_rounded,
                      size: 18,
                      color: PartnerTheme.dangerRose,
                    ),
                    label: Text(
                      'PDF সেভ (${PartnerFinanceService.toBn(selectedCount)})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PartnerTheme.dangerRose,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: const BorderSide(color: PartnerTheme.dangerRose),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: items.isEmpty
                        ? null
                        : () => _exportPdf(items, printNow: true),
                    icon: const Icon(Icons.print_rounded, size: 18),
                    label: const Text(
                      'প্রিন্ট করুন',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A3D7A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
