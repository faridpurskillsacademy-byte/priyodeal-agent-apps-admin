import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import 'finance_service.dart';

/// Real report file export: builds an actual PDF (Bangla font embedded)
/// or Excel (.xlsx) file and opens the Android share/save sheet.
/// No fake "API pending" success messages.
class ReportExport {
  static String _stamp() {
    final n = DateTime.now();
    String p(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${p(n.month)}${p(n.day)}-${p(n.hour)}${p(n.minute)}';
  }

  static Future<File> _write(String name, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  static Future<void> _share(File f, String mime, String title) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(f.path, mimeType: mime)], subject: title),
    );
  }

  /// Generic table -> PDF file, then share/print sheet.
  static Future<void> sharePdf({
    required String title,
    String subtitle = '',
    required List<String> headers,
    required List<List<String>> rows,
    List<String> totals = const [],
    String filePrefix = 'priyodeal-report',
  }) async {
    final bytes = await buildPdfBytes(
      title: title,
      subtitle: subtitle,
      headers: headers,
      rows: rows,
      totals: totals,
    );
    final f = await _write('$filePrefix-${_stamp()}.pdf', bytes);
    await _share(f, 'application/pdf', title);
  }

  /// Wraps a high-DPI Flutter-rendered PNG (100% native Bangla shaping, zero
  /// broken conjuncts) into an A4 PDF and saves it directly to Downloads.
  static Future<File> saveImageAsPdfToDownloads({
    required Uint8List pngBytes,
    String filePrefix = 'priyodeal-voucher',
  }) async {
    final doc = pw.Document();
    final img = pw.MemoryImage(pngBytes);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Center(
          child: pw.Image(img, fit: pw.BoxFit.contain),
        ),
      ),
    );
    final bytes = await doc.save();
    final fileName = '$filePrefix-${_stamp()}.pdf';
    if (Platform.isAndroid) {
      try {
        final dlDir = Directory('/storage/emulated/0/Download');
        if (await dlDir.exists()) {
          final f = File('${dlDir.path}/$fileName');
          await f.writeAsBytes(bytes, flush: true);
          return f;
        }
      } catch (_) {}
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          final f = File('${ext.path}/$fileName');
          await f.writeAsBytes(bytes, flush: true);
          return f;
        }
      } catch (_) {}
    }
    final docs = await getApplicationDocumentsDirectory();
    final f = File('${docs.path}/$fileName');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  /// Saves a real Bangla-font PDF directly to Downloads (or app documents fallback)
  /// and returns the saved [File].
  static Future<File> savePdfToDownloads({
    required String title,
    String subtitle = '',
    required List<String> headers,
    required List<List<String>> rows,
    List<String> totals = const [],
    String filePrefix = 'priyodeal-voucher',
  }) async {
    final bytes = await buildPdfBytes(
      title: title,
      subtitle: subtitle,
      headers: headers,
      rows: rows,
      totals: totals,
    );
    final fileName = '$filePrefix-${_stamp()}.pdf';
    if (Platform.isAndroid) {
      try {
        final dlDir = Directory('/storage/emulated/0/Download');
        if (await dlDir.exists()) {
          final f = File('${dlDir.path}/$fileName');
          await f.writeAsBytes(bytes, flush: true);
          return f;
        }
      } catch (_) {}
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          final f = File('${ext.path}/$fileName');
          await f.writeAsBytes(bytes, flush: true);
          return f;
        }
      } catch (_) {}
    }
    final docs = await getApplicationDocumentsDirectory();
    final f = File('${docs.path}/$fileName');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  static Future<Uint8List> buildPdfBytes({
    required String title,
    String subtitle = '',
    required List<String> headers,
    required List<List<String>> rows,
    List<String> totals = const [],
  }) async {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSansBengali-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSansBengali-Bold.ttf'),
    );
    pw.MemoryImage? logoImage;
    try {
      final logoData = await rootBundle.load('assets/images/app_logo.png');
      logoImage = pw.MemoryImage(logoData.buffer.asUint8List());
    } catch (_) {}
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImage != null) ...[
                pw.Image(logoImage, width: 42, height: 42),
                pw.SizedBox(width: 10),
              ],
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'PriyoDeal',
                    style: pw.TextStyle(
                      font: bold,
                      fontSize: 13,
                      color: const PdfColor.fromInt(0xFF0D52C4),
                    ),
                  ),
                  pw.Text(title, style: pw.TextStyle(font: bold, fontSize: 16)),
                  if (subtitle.isNotEmpty)
                    pw.Text(subtitle, style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows,
            headerStyle: pw.TextStyle(font: bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColor.fromInt(0xFFE8F5E9)),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          ),
          if (totals.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            for (final t in totals)
              pw.Text(t, style: pw.TextStyle(font: bold, fontSize: 11)),
          ],
        ],
      ),
    );
    return doc.save();
  }

  /// Generic table -> Excel (.xlsx) file, then share sheet.
  static Future<void> shareExcel({
    required String title,
    String subtitle = '',
    required List<String> headers,
    required List<List<String>> rows,
    List<String> totals = const [],
    String filePrefix = 'priyodeal-report',
  }) async {
    final bytes = buildExcelBytes(
      title: title,
      subtitle: subtitle,
      headers: headers,
      rows: rows,
      totals: totals,
    );
    final f = await _write('$filePrefix-${_stamp()}.xlsx', bytes);
    await _share(
      f,
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      title,
    );
  }

  static List<int> buildExcelBytes({
    required String title,
    String subtitle = '',
    required List<String> headers,
    required List<List<String>> rows,
    List<String> totals = const [],
  }) {
    final book = Excel.createExcel();
    final sheet = book[book.getDefaultSheet() ?? 'Sheet1'];
    CellValue cell(String v) {
      final n = double.tryParse(v.replaceAll(',', ''));
      // Keep ids/phones (leading zero, long digits) as text.
      if (n != null &&
          !v.startsWith('0') &&
          v.replaceAll(RegExp(r'[^0-9]'), '').length <= 12) {
        return DoubleCellValue(n);
      }
      return TextCellValue(v);
    }

    sheet.appendRow([TextCellValue(title)]);
    if (subtitle.isNotEmpty) sheet.appendRow([TextCellValue(subtitle)]);
    sheet.appendRow(headers.map(TextCellValue.new).toList());
    for (final r in rows) {
      sheet.appendRow(r.map(cell).toList());
    }
    for (final t in totals) {
      sheet.appendRow([TextCellValue(t)]);
    }
    final out = book.encode();
    if (out == null) throw StateError('Excel file তৈরি করা যায়নি');
    return out;
  }

  // ---- Ledger transactions (দৈনিক লেনদেন / হিসাব রিপোর্ট) ----
  static List<List<String>> transactionRows(List<LedgerTransaction> list) {
    String d(DateTime t) =>
        '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
    return list
        .map((t) => [
              d(t.timestamp),
              t.customerName,
              t.category.isEmpty ? t.note : t.category,
              t.type == TransactionType.cashIn ? 'প্রাপ্তি (+)' : 'প্রদান (-)',
              t.amount.toStringAsFixed(2),
              t.accountType,
            ])
        .toList();
  }

  static const transactionHeaders = [
    'তারিখ',
    'নাম',
    'ক্যাটাগরি/নোট',
    'ধরন',
    'পরিমাণ (৳)',
    'অ্যাকাউন্ট',
  ];

  static Future<void> shareTransactions({
    required bool isExcel,
    required String title,
    String subtitle = '',
    required List<LedgerTransaction> list,
    required double totalIn,
    required double totalOut,
  }) async {
    final totals = [
      'মোট প্রাপ্তি (+): ${PartnerFinanceService.formatTaka(totalIn)}',
      'মোট প্রদান (-): ${PartnerFinanceService.formatTaka(totalOut)}',
      'ব্যালেন্স: ${PartnerFinanceService.formatTaka(totalIn - totalOut)}',
    ];
    if (isExcel) {
      await shareExcel(
        title: title,
        subtitle: subtitle,
        headers: transactionHeaders,
        rows: transactionRows(list),
        totals: totals,
        filePrefix: 'priyodeal-ledger',
      );
    } else {
      await sharePdf(
        title: title,
        subtitle: subtitle,
        headers: transactionHeaders,
        rows: transactionRows(list),
        totals: totals,
        filePrefix: 'priyodeal-ledger',
      );
    }
  }
}
