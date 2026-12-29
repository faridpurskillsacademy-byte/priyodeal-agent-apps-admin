import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../screens/add_account_screen.dart';

Widget buildAccountBrandLogo(PaymentAccount acc, bool isBank, {double size = 46}) {
  final key = '${acc.provider ?? ''} ${acc.name}'.toLowerCase();
  Color bg = isBank ? const Color(0xFF0C2E6B) : const Color(0xFFE2136E);
  String shortLabel = isBank ? 'BANK' : 'MFS';

  if (key.contains('brac') || key.contains('ব্র্যাক')) {
    bg = const Color(0xFF005BAC);
    shortLabel = 'BRAC';
  } else if (key.contains('dbbl') || key.contains('dutch') || key.contains('ডাচ')) {
    bg = const Color(0xFF006A4E);
    shortLabel = 'DBBL';
  } else if (key.contains('islami') || key.contains('ইসলামী')) {
    bg = const Color(0xFF047857);
    shortLabel = 'IBBL';
  } else if (key.contains('city') || key.contains('সিটি')) {
    bg = const Color(0xFFDC2626);
    shortLabel = 'CITY';
  } else if (key.contains('sonali') || key.contains('সোনালী')) {
    bg = const Color(0xFFB45309);
    shortLabel = 'SBL';
  } else if (key.contains('prime') || key.contains('প্রাইম')) {
    bg = const Color(0xFF0369A1);
    shortLabel = 'PRIME';
  } else if (key.contains('ebl') || key.contains('eastern')) {
    bg = const Color(0xFF1D4ED8);
    shortLabel = 'EBL';
  } else if (key.contains('bkash') || key.contains('বিকাশ')) {
    bg = const Color(0xFFE2136E);
    shortLabel = 'bKash';
  } else if (key.contains('nagad') || key.contains('নগদ')) {
    bg = const Color(0xFFEA580C);
    shortLabel = 'Nagad';
  } else if (key.contains('rocket') || key.contains('রকেট')) {
    bg = const Color(0xFF7E22CE);
    shortLabel = 'Rocket';
  } else if (key.contains('upay') || key.contains('উপায়')) {
    bg = const Color(0xFF0284C7);
    shortLabel = 'Upay';
  }

  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: bg,
      shape: BoxShape.circle,
    ),
    alignment: Alignment.center,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          isBank ? Icons.account_balance_rounded : Icons.send_rounded,
          color: Colors.white,
          size: size * 0.38,
        ),
        Text(
          shortLabel,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.17,
            fontWeight: FontWeight.w800,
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
  VoidCallback? onSeeMore,
}) async {
  const deepNavy = Color(0xFF0C2E6B);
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
        final borderCol =
            isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
        final mutedCol =
            isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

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

        return Container(
          height: MediaQuery.of(ctx).size.height * 0.78,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isBank ? 'ব্যাংক অ্যাকাউন্ট' : 'এমএফএস অ্যাকাউন্ট',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (onSeeMore != null)
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        onSeeMore();
                      },
                      child: const Text(
                        'আরও দেখুন',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: deepNavy,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setSheetState(() => query = v.trim()),
                decoration: InputDecoration(
                  hintText: 'নাম, ফোন বা প্রোভাইডার দ্বারা অনুসন্ধান করুন...',
                  hintStyle: TextStyle(fontSize: 13, color: mutedCol),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: isDark ? Colors.white70 : deepNavy,
                  ),
                  filled: true,
                  fillColor: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF3F5F8),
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
              const SizedBox(height: 14),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          isBank
                              ? 'কোনো ব্যাংক অ্যাকাউন্ট পাওয়া যায়নি'
                              : 'কোনো এমএফএস অ্যাকাউন্ট পাওয়া যায়নি',
                          style: TextStyle(fontSize: 13, color: mutedCol),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final acc = filtered[i];
                          final isSelected = currentSelection?.id == acc.id;
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.pop(ctx, acc),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected ? deepNavy : borderCol,
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  buildAccountBrandLogo(acc, isBank, size: 42),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          acc.name,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if ((acc.accountNumber ?? '')
                                            .trim()
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            acc.accountNumber!,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: mutedCol,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        PartnerFinanceService.formatTaka(
                                          acc.balance,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: mutedCol,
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
              const SizedBox(height: 12),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AddAccountScreen(),
                      ),
                    );
                    if (ctx.mounted) setSheetState(() {});
                  },
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text(
                    'অ্যাকাউন্ট যোগ করুন',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: deepNavy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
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
