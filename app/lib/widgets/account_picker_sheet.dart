import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../screens/add_account_screen.dart';

Widget buildAccountBrandLogo(PaymentAccount acc, bool isBank, {double size = 46}) {
  final key = '${acc.provider ?? ''} ${acc.name}'.toLowerCase();
  Color bg = isBank ? const Color(0xFF1D438A) : const Color(0xFF4F46E5);
  Color accent = const Color(0xFFF59E0B);
  String shortLabel = isBank ? 'BANK' : 'MFS';

  if (key.contains('brac') || key.contains('ব্র্যাক')) {
    bg = const Color(0xFF005BAC);
    accent = const Color(0xFFF7B500);
    shortLabel = 'BRAC';
  } else if (key.contains('dbbl') || key.contains('dutch') || key.contains('ডাচ')) {
    bg = const Color(0xFF006A4E);
    accent = const Color(0xFFE11D48);
    shortLabel = 'DBBL';
  } else if (key.contains('islami') || key.contains('ইসলামী')) {
    bg = const Color(0xFF047857);
    accent = const Color(0xFFF59E0B);
    shortLabel = 'IBBL';
  } else if (key.contains('city') || key.contains('সিটি')) {
    bg = const Color(0xFFDC2626);
    accent = const Color(0xFF1E293B);
    shortLabel = 'CITY';
  } else if (key.contains('sonali') || key.contains('সোনালী')) {
    bg = const Color(0xFFB45309);
    accent = const Color(0xFF065F46);
    shortLabel = 'SBL';
  } else if (key.contains('prime') || key.contains('প্রাইম')) {
    bg = const Color(0xFF0369A1);
    accent = const Color(0xFF38BDF8);
    shortLabel = 'PRIME';
  } else if (key.contains('ebl') || key.contains('eastern')) {
    bg = const Color(0xFF1D4ED8);
    accent = const Color(0xFFFACC15);
    shortLabel = 'EBL';
  } else if (key.contains('bkash') || key.contains('বিকাশ')) {
    bg = const Color(0xFFE2136E);
    accent = const Color(0xFFFFFFFF);
    shortLabel = 'bKash';
  } else if (key.contains('nagad') || key.contains('নগদ')) {
    bg = const Color(0xFFEA580C);
    accent = const Color(0xFFFACC15);
    shortLabel = 'Nagad';
  } else if (key.contains('rocket') || key.contains('রকেট')) {
    bg = const Color(0xFF7E22CE);
    accent = const Color(0xFFE9D5FF);
    shortLabel = 'Rocket';
  } else if (key.contains('upay') || key.contains('উপায়')) {
    bg = const Color(0xFF0284C7);
    accent = const Color(0xFFFACC15);
    shortLabel = 'Upay';
  }

  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [bg, bg.withValues(alpha: 0.82)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(size * 0.26),
      border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          isBank ? Icons.account_balance_rounded : Icons.phone_android_rounded,
          color: Colors.white,
          size: size * 0.36,
        ),
        Text(
          shortLabel,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.19,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
          ),
          maxLines: 1,
          overflow: TextOverflow.clip,
        ),
      ],
    ),
  );
}

Future<PaymentAccount?> showPaymentAccountPicker({
  required BuildContext context,
  required String providerType, // 'bank' | 'mfs'
  PaymentAccount? currentSelection,
}) async {
  final isBank = providerType == 'bank';
  String query = '';

  return showModalBottomSheet<PaymentAccount>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? const Color(0xFF111C33) : Colors.white;
        final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
        final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

        final allTypeAccounts = PartnerFinanceService.accounts
            .where((a) => a.type == providerType)
            .toList();
        final filtered = allTypeAccounts.where((a) {
          final q = query.toLowerCase();
          if (q.isEmpty) return true;
          return a.name.toLowerCase().contains(q) ||
              (a.provider?.toLowerCase().contains(q) ?? false) ||
              (a.accountNumber?.toLowerCase().contains(q) ?? false);
        }).toList();
        final totalBal = allTypeAccounts.fold<double>(0, (s, a) => s + a.balance);

        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: borderCol, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isBank ? 'ব্যাংক অ্যাকাউন্ট\nনির্বাচন করুন' : 'মোবাইল ব্যাংকিং\nনির্বাচন করুন',
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, height: 1.2),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AddAccountScreen()),
                      );
                      if (ctx.mounted) setSheetState(() {});
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      isBank ? 'ব্যাংক যোগ করুন' : 'অ্যাকাউন্ট যোগ করুন',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF28559A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setSheetState(() => query = v.trim()),
                decoration: InputDecoration(
                  hintText: 'খুঁজুন...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: isDark ? borderCol : const Color(0xFF475569)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF28559A).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isBank ? Icons.account_balance_rounded : Icons.phone_android_rounded,
                          size: 14,
                          color: const Color(0xFF28559A),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${isBank ? 'ব্যাংক' : 'মোবাইল ব্যাংকিং'}: ${PartnerFinanceService.toBn(allTypeAccounts.length)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF28559A)),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'মোট: ${PartnerFinanceService.formatTaka(totalBal)}',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      isBank ? 'কোনো ব্যাংক অ্যাকাউন্ট পাওয়া যায়নি' : 'কোনো মোবাইল ব্যাংকিং অ্যাকাউন্ট পাওয়া যায়নি',
                      style: TextStyle(fontSize: 12.5, color: mutedCol),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.42),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final acc = filtered[i];
                      final sel = currentSelection?.id == acc.id;
                      final accNo = (acc.accountNumber != null && acc.accountNumber!.isNotEmpty)
                          ? acc.accountNumber!
                          : 'N/A';
                      final providerName = (acc.provider != null && acc.provider!.isNotEmpty)
                          ? acc.provider!
                          : acc.name;

                      return InkWell(
                        onTap: () => Navigator.pop(ctx, acc),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: sel ? const Color(0xFF28559A).withValues(alpha: 0.06) : bg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: sel ? const Color(0xFF28559A) : borderCol,
                              width: sel ? 1.6 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              buildAccountBrandLogo(acc, isBank),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'অ্যাকাউন্ট নং: $accNo',
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'নাম: ${acc.name}',
                                      style: TextStyle(fontSize: 11.5, color: mutedCol, fontWeight: FontWeight.w600),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${isBank ? 'ব্যাংকের নাম' : 'মাধ্যম'}: $providerName',
                                      style: TextStyle(fontSize: 11, color: mutedCol),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    PartnerFinanceService.formatTaka(acc.balance),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Icon(
                                    sel ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
                                    size: 18,
                                    color: sel ? const Color(0xFF28559A) : mutedCol,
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
            ],
          ),
        );
      },
    ),
  );
}
