import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';

/// Real scannable Code 128 barcode painter (pure-Dart `barcode`
/// package). Replaces the old decorative fake bars: what is drawn
/// here is what a scanner reads back as [code].
class RealBarcodePainter extends CustomPainter {
  final String code;
  final Color color;

  const RealBarcodePainter({required this.code, this.color = Colors.black});

  /// Barcode elements for [code], or null when it cannot be encoded.
  static List<BarcodeElement>? elementsFor(String code) {
    final data = code.trim();
    if (data.isEmpty) return null;
    try {
      return Barcode.code128().make(data, width: 1000, height: 100).toList();
    } catch (_) {
      return null;
    }
  }

  static bool isEncodable(String code) => elementsFor(code) != null;

  @override
  void paint(Canvas canvas, Size size) {
    final elements = elementsFor(code);
    if (elements == null) return;
    final totalWidth = elements.fold<double>(0, (s, e) => s + e.width);
    if (totalWidth <= 0) return;
    // Quiet zones on both sides so scanners can lock on.
    final quiet = size.width * 0.04;
    final unit = (size.width - quiet * 2) / totalWidth;
    final paint = Paint()..color = color;
    var x = quiet;
    for (final e in elements) {
      final w = e.width * unit;
      if (e is BarcodeBar && e.black) {
        canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      }
      x += w;
    }
  }

  @override
  bool shouldRepaint(covariant RealBarcodePainter old) =>
      old.code != code || old.color != color;
}
