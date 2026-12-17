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
  String get _hintText => widget.bn ? 'ক্যাটাগরি বেছে নিন' : 'Select category';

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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<int>(
          key: const ValueKey('business-category-dropdown'),
          initialValue: _loading || _failed ? null : _selectedId,
          isExpanded: true,
          decoration: _decoration(),
          hint: Text(_loading ? _loadingText : _hintText),
          items: _categories
              .map(
                (c) => DropdownMenuItem<int>(
                  value: c.id,
                  child: Text(
                    c.icon.isNotEmpty && c.icon.length <= 2
                        ? '${c.icon} ${c.name(bn: widget.bn)}'
                        : c.name(bn: widget.bn),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: _loading || _failed
              ? null
              : (value) {
                  setState(() => _selectedId = value);
                  widget.onChanged(value);
                },
          validator: (value) {
            if (!widget.required) return null;
            // While loading / after a load failure the error row below
            // explains it; still block submit until a category is chosen.
            if (value == null) return _failed ? _errorText : _requiredText;
            return null;
          },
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
