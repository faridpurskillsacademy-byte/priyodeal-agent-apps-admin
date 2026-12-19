import 'package:flutter_test/flutter_test.dart';
import 'package:priyodeal_partner/services/finance_service.dart';
import 'package:priyodeal_partner/services/report_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Home period filter', () {
    final now = DateTime(2026, 12, 20, 10);
    test('today / yesterday / week / month / all boundaries', () {
      expect(PartnerFinanceService.inPeriod(DateTime(2026, 12, 20, 0, 1), 'today', now), isTrue);
      expect(PartnerFinanceService.inPeriod(DateTime(2026, 12, 19, 23, 59), 'today', now), isFalse);
      expect(PartnerFinanceService.inPeriod(DateTime(2026, 12, 19, 12), 'yesterday', now), isTrue);
      expect(PartnerFinanceService.inPeriod(DateTime(2026, 12, 14, 12), 'week', now), isTrue);
      expect(PartnerFinanceService.inPeriod(DateTime(2026, 12, 13, 12), 'week', now), isFalse);
      expect(PartnerFinanceService.inPeriod(DateTime(2026, 12, 1), 'month', now), isTrue);
      expect(PartnerFinanceService.inPeriod(DateTime(2026, 11, 30), 'month', now), isFalse);
      expect(PartnerFinanceService.inPeriod(DateTime(2020, 1, 1), 'all', now), isTrue);
    });
  });

  group('Real PDF / Excel export', () {
    test('PDF bytes are a real PDF with Bangla title', () async {
      final bytes = await ReportExport.buildPdfBytes(
        title: 'দৈনিক লেনদেন রিপোর্ট',
        headers: const ['তারিখ', 'নাম', 'পরিমাণ (৳)'],
        rows: const [
          ['20/12/2026', 'রহিম', '1500.00'],
        ],
        totals: const ['মোট: ৳1,500'],
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('Excel bytes are a real xlsx (zip) file', () {
      final bytes = ReportExport.buildExcelBytes(
        title: 'দৈনিক লেনদেন রিপোর্ট',
        headers: const ['তারিখ', 'নাম', 'পরিমাণ (৳)'],
        rows: const [
          ['20/12/2026', 'রহিম', '1500.00'],
        ],
      );
      expect(bytes.length, greaterThan(1000));
      expect(bytes[0], 0x50); // P
      expect(bytes[1], 0x4B); // K (zip/xlsx)
    });
  });
}
