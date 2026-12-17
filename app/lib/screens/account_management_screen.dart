import 'package:flutter/material.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'account_history_screen.dart';
import 'transfer_screen.dart';
import 'add_account_screen.dart';

class AccountManagementScreen extends StatefulWidget {
  const AccountManagementScreen({super.key});

  @override
  State<AccountManagementScreen> createState() => _AccountManagementScreenState();
}

class _AccountManagementScreenState extends State<AccountManagementScreen> {
  Future<void> _openTransferPage() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddTransferScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _openAddAccountPage() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddAccountScreen()));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ব্যাংক ও এমএফএস অ্যাকাউন্ট', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: _openTransferPage,
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('ট্রান্সফার', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        itemCount: PartnerFinanceService.accounts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final acc = PartnerFinanceService.accounts[index];
          final metaParts = [
            if (acc.provider != null && acc.provider!.isNotEmpty) acc.provider!,
            if (acc.accountNumber != null && acc.accountNumber!.isNotEmpty) acc.accountNumber!,
            'হিস্ট্রি দেখতে ট্যাপ করুন ›',
          ];

          return InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AccountHistoryScreen(accountType: acc.type)),
              );
              if (mounted) setState(() {});
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      acc.type == 'cash'
                          ? Icons.account_balance_wallet_outlined
                          : (acc.type == 'bank' ? Icons.account_balance_outlined : Icons.phone_android_rounded),
                      color: PartnerTheme.primaryBlue,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(acc.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                        const SizedBox(height: 2),
                        Text(metaParts.join(' • '), style: const TextStyle(fontSize: 10.5, color: Colors.grey), overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(PartnerFinanceService.formatTaka(acc.balance), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddAccountPage,
        icon: const Icon(Icons.add_rounded),
        label: const Text('নতুন অ্যাকাউন্ট', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}
