import 'package:flutter/material.dart';

import '../services/business_category_service.dart';

const _brand = Color(0xFF0047AB);

/// Dynamic business-category dropdown (GET business-categories).
/// Reuses the existing auth-field / profile-dialog styling; handles
/// loading, error + retry, and required validation (when in a Form).
class BusinessCategoryDropdown extends StatefulWidget {
  const BusinessCategoryDropdown({
    super.key,
    required this.bn,
    required this.selectedId,
    required this.onChanged,
    this.authStyle = false,
    this.required = true,
  });

  final bool bn;
  final int? selectedId;
  final ValueChanged<int?> onChanged;

  /// true = registration field style, false = profile dialog style.
  final bool authStyle;
  final bool required;

  @override
  State<BusinessCategoryDropdown> createState() =>
      _BusinessCategoryDropdownState();
}

class _BusinessCategoryDropdownState extends State<BusinessCategoryDropdown> {
  List<BusinessCategory> _categories = const [];
  bool _loading = true;
  bool _failed = false;
  int? _selectedId;

  String get _label => widget.bn ? 'ব্যবসার ক্যাটাগরি' : 'Business category';
  String get _loadingText =>
      widget.bn ? 'ক্যাটাগরি লোড হচ্ছে…' : 'Loading categories…';
  String get _errorText =>
      widget.bn ? 'ক্যাটাগরি লোড হয়নি' : 'Could not load categories';
  String get _retryText => widget.bn ? 'আবার চেষ্টা করুন' : 'Retry';
  String get _requiredText => widget.bn
      ? 'ব্যবসার ক্যাটাগরি বেছে নিন'
      : 'Select your business category';

  @override
  void initState() {
    super.initState();
    _selectedId = widget.selectedId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final categories = await BusinessCategoryService.fetch();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _loading = false;
        // Keep the current selection only if the server still lists it.
        if (_selectedId != null &&
            !categories.any((c) => c.id == _selectedId)) {
          _selectedId = null;
          widget.onChanged(null);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  InputDecoration _decoration() {
    if (widget.authStyle) {
      return InputDecoration(
        labelText: _label,
        prefixIcon: const Icon(Icons.category_outlined, color: _brand),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD7E3F5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _brand, width: 1.6),
        ),
      );
    }
    return InputDecoration(
      labelText: _label,
      border: const OutlineInputBorder(),
      isDense: true,
    );
  }

  String _displayOf(BusinessCategory c) =>
      c.icon.isNotEmpty && c.icon.length <= 2
          ? '${c.icon} ${c.name(bn: widget.bn)}'
          : c.name(bn: widget.bn);

  Future<void> _openSearchablePicker(FormFieldState<int> field) async {
    if (_loading || _failed) return;
    String query = '';
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = query.trim().toLowerCase();
          final matches = q.isEmpty
              ? _categories
              : _categories.where((c) {
                  return c.name(bn: true).toLowerCase().contains(q) ||
                      c.name(bn: false).toLowerCase().contains(q);
                }).toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.9,
            expand: false,
            builder: (ctx, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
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
                    autofocus: true,
                    onChanged: (v) => setSheetState(() => query = v),
                    decoration: InputDecoration(
                      hintText: widget.bn
                          ? 'ক্যাটাগরি খুঁজুন (মুদি, ইলেকট্রনিক্স, বেবি শপ...)'
                          : 'Search category (grocery, electronics, baby shop...)',
                      prefixIcon: const Icon(Icons.search_rounded, color: _brand),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: matches.isEmpty
                        ? Center(
                            child: Text(
                              widget.bn
                                  ? 'কোনো ক্যাটাগরি পাওয়া যায়নি'
                                  : 'No matching category found',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: matches.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final c = matches[i];
                              final sel = c.id == _selectedId;
                              return ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: sel
                                        ? _brand
                                        : const Color(0xFFD7E3F5),
                                  ),
                                ),
                                tileColor: sel
                                    ? _brand.withValues(alpha: 0.08)
                                    : null,
                                title: Text(
                                  _displayOf(c),
                                  style: TextStyle(
                                    fontWeight: sel
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: sel ? _brand : null,
                                  ),
                                ),
                                trailing: sel
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: _brand,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(ctx, c.id),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedId = picked);
      field.didChange(picked);
      widget.onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedCat = _categories.where((c) => c.id == _selectedId).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FormField<int>(
          key: const ValueKey('business-category-dropdown'),
          initialValue: _loading || _failed ? null : _selectedId,
          validator: (value) {
            if (!widget.required) return null;
            if ((value ?? _selectedId) == null) {
              return _failed ? _errorText : _requiredText;
            }
            return null;
          },
          builder: (field) => InkWell(
            onTap: () => _openSearchablePicker(field),
            borderRadius: BorderRadius.circular(14),
            child: InputDecorator(
              decoration: _decoration().copyWith(
                errorText: field.errorText,
                suffixIcon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: _brand,
                ),
              ),
              isEmpty: selectedCat == null && !_loading,
              child: _loading
                  ? Text(
                      _loadingText,
                      style: TextStyle(color: Colors.grey.shade600),
                      overflow: TextOverflow.ellipsis,
                    )
                  : (selectedCat != null
                      ? Text(
                          _displayOf(selectedCat),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        )
                      : const SizedBox.shrink()),
            ),
          ),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(
              key: ValueKey('business-category-loading'),
              color: _brand,
              minHeight: 2,
            ),
          ),
        if (_failed)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _errorText,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('business-category-retry'),
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(_retryText),
                  style: TextButton.styleFrom(foregroundColor: _brand),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
