import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/auth_service.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_image_thumb.dart';

/// Unique Shop QR Code screen for every Business Shop.
/// Customers scanning this QR code can view all products of this shop.
class ShopQrCodeScreen extends StatelessWidget {
  const ShopQrCodeScreen({super.key});

  String _shopCode() {
    final acc = AuthService.cachedAccount;
    final parsedId = int.tryParse((acc?.id ?? '').trim());
    final seq = (parsedId != null && parsedId > 0) ? parsedId : 1;
    return 'PDM${seq.toString().padLeft(4, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final shopName = PartnerFinanceService.activeOutletName;
    final code = _shopCode();
    final qrUrl = 'https://priyodeal.com/shop/$code';
    final products = PartnerFinanceService.products;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'দোকানের কিউআর কোড',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'লিংক শেয়ার করুন',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => SharePlus.instance.share(
              ShareParams(
                text:
                    '$shopName — আমাদের দোকানের সকল পণ্য দেখতে নিচের লিংকে ভিজিট করুন বা QR কোড স্ক্যান করুন:\n$qrUrl',
                subject: '$shopName (প্রিয়ডিল শপ)',
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'শপ আইডি: $code',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: PartnerTheme.primaryBlue,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  shopName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'যেকোনো গ্রাহক এই কিউআর কোড স্ক্যান করে আপনার দোকানের সকল পণ্য (${PartnerFinanceService.toBn(products.length)}টি) দেখতে পারবেন',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: mutedCol, height: 1.4),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                  ),
                  child: SizedBox(
                    width: 210,
                    height: 210,
                    child: CustomPaint(
                      painter: _QrCodePainter(data: qrUrl),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SelectableText(
                  qrUrl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: mutedCol,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: qrUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('দোকানের QR লিংক কপি হয়েছে ✓'),
                              backgroundColor: PartnerTheme.primaryBlue,
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('লিংক কপি'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(
                            text:
                                '$shopName — আমাদের দোকানের সকল পণ্য দেখতে ভিজিট করুন:\n$qrUrl',
                            subject: '$shopName QR লিংক',
                          ),
                        ),
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: const Text('শেয়ার করুন'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: PartnerTheme.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'গ্রাহক যেসব পণ্য দেখতে পাবেন',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              Text(
                '${PartnerFinanceService.toBn(products.length)}টি পণ্য',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: mutedCol,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (products.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Text(
                'এখনো কোনো পণ্য যুক্ত করা হয়নি। পণ্য ও স্টকে পণ্য যুক্ত করলে এখানে স্বয়ংক্রিয়ভাবে দেখাবে।',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: mutedCol),
              ),
            )
          else
            ...products.map((p) {
              final imgPath =
                  (p.imageAsset != null && p.imageAsset!.isNotEmpty)
                      ? p.imageAsset!
                      : PartnerFinanceService.defaultImageForProduct(
                          p.name,
                          p.category,
                        );
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: ProductImageThumb(
                          imagePath: imgPath,
                          fit: BoxFit.cover,
                          fallback: const Icon(
                            Icons.inventory_2_outlined,
                            color: PartnerTheme.primaryBlue,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${p.category} • স্টক: ${PartnerFinanceService.toBn(p.stock)} ${p.unit}',
                            style: TextStyle(fontSize: 11, color: mutedCol),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      PartnerFinanceService.formatTaka(p.sellPrice),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _QrCodePainter extends CustomPainter {
  final String data;

  _QrCodePainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    final bc = Barcode.qrCode();
    final elements = bc.make(
      data,
      width: size.width,
      height: size.height,
      drawText: false,
    );
    final paint = Paint()..color = const Color(0xFF0C2340);
    for (final el in elements) {
      if (el is BarcodeBar && el.black) {
        canvas.drawRect(
          Rect.fromLTWH(el.left, el.top, el.width, el.height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrCodePainter oldDelegate) =>
      oldDelegate.data != data;
}
