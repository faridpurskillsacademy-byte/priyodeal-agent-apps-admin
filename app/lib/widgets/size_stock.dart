import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

/// Garments sizes, in display order.
const List<String> garmentSizes = ['M', 'L', 'XL', 'XXL'];

/// Compact per-size stock label, e.g. 'M:10  L:5  XL:0  XXL:2'.
String formatSizeStock(BusinessProduct p) => p.orderedSizes
    .map((s) => '$s:${PartnerFinanceService.toBn(p.sizeStock[s] ?? 0)}')
    .join('  ');

/// Reads M/L/XL/XXL quantity controllers into a size_stock map.
/// Empty fields count as 0; all four sizes are always sent so the
/// server total (sum) matches what the user typed.
Map<String, double> sizeStockFromControllers(
  Map<String, TextEditingController> controllers,
) {
  return {
    for (final size in garmentSizes)
      size: double.tryParse(controllers[size]?.text.trim() ?? '') ?? 0,
  };
}

/// Controllers prefilled from an existing size_stock map (edit form).
Map<String, TextEditingController> sizeStockControllers(
  Map<String, double> sizeStock,
) {
  return {
    for (final size in garmentSizes)
      size: TextEditingController(
        text: (sizeStock[size] ?? 0) > 0
            ? (sizeStock[size]!).toStringAsFixed(0)
            : '',
      ),
  };
}

void disposeSizeStockControllers(
  Map<String, TextEditingController> controllers,
) {
  for (final c in controllers.values) {
    c.dispose();
  }
}

/// M / L / XL / XXL quantity fields in one compact row, using the
/// same filled-field style as the add-product form. [fillColor] null
/// keeps the outlined dialog style (inventory edit).
class SizeStockFields extends StatelessWidget {
  const SizeStockFields({
    super.key,
    required this.controllers,
    this.fillColor,
    this.onChanged,
  });

  final Map<String, TextEditingController> controllers;
  final Color? fillColor;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final total = sizeStockFromControllers(controllers).values
        .fold(0.0, (sum, q) => sum + q);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'সাইজ অনুযায়ী স্টক',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < garmentSizes.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  key: ValueKey('size-stock-${garmentSizes[i]}'),
                  controller: controllers[garmentSizes[i]],
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  onChanged: (_) => onChanged?.call(),
                  decoration: InputDecoration(
                    labelText: garmentSizes[i],
                    hintText: '0',
                    filled: fillColor != null,
                    fillColor: fillColor,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        fillColor != null ? 14 : 4,
                      ),
                      borderSide: fillColor != null
                          ? BorderSide.none
                          : const BorderSide(),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'মোট স্টক: ${PartnerFinanceService.toBn(total)}',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: PartnerTheme.primaryBlue,
          ),
        ),
      ],
    );
  }
}

/// POS size picker: only sizes with stock > 0 are selectable.
/// [cartQtyOf] (optional) shows how many of each size are already in
/// the cart and blocks picking beyond the size stock. Returns the
/// chosen size, or null when dismissed.
Future<String?> showSizePickerDialog(
  BuildContext context,
  BusinessProduct p, {
  int Function(String size)? cartQtyOf,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            p.name,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          const Text(
            'সাইজ বেছে নিন',
            style: TextStyle(fontSize: 11.5, color: Colors.grey),
          ),
        ],
      ),
      content: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: p.orderedSizes.map((size) {
          final stock = p.sizeStock[size] ?? 0;
          final inCart = cartQtyOf?.call(size) ?? 0;
          final selectable = stock > 0 && inCart < stock.floor();
          return ChoiceChip(
            key: ValueKey('pos-size-$size'),
            label: Text(
              inCart > 0
                  ? '$size (স্টক ${PartnerFinanceService.toBn(stock)}, কার্টে ${PartnerFinanceService.toBn(inCart)})'
                  : '$size (স্টক ${PartnerFinanceService.toBn(stock)})',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            selected: false,
            onSelected: selectable ? (_) => Navigator.pop(ctx, size) : null,
          );
        }).toList(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('বাতিল'),
        ),
      ],
    ),
  );
}
