import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Validates an 11-digit Bangladesh mobile banking number (01XXXXXXXXX).
/// Returns null if valid, or a Bengali error message if invalid.
String? validateMobileBankingNumber(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length != 11 || !digits.startsWith('01')) {
    return 'সঠিক ১১ সংখ্যার মোবাইল ব্যাংকিং নম্বর দিন (01XXXXXXXXX)';
  }
  return null;
}

/// Mandatory password verification dialog required before EVERY withdrawal
/// anywhere in the app (Online Payout, Business Referral, Personal Wallet).
Future<bool> verifyWithdrawalPassword(BuildContext context) async {
  final pwdCtrl = TextEditingController();
  bool obscure = true;
  String? err;

  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: PartnerTheme.primaryBlue),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'পাসওয়ার্ড ভেরিফিকেশন',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'উত্তোলন নিশ্চিত করতে আপনার ৬ সংখ্যার অ্যাকাউন্ট পাসওয়ার্ড দিন।',
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pwdCtrl,
              autofocus: true,
              obscureText: obscure,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: '৬ সংখ্যার পাসওয়ার্ড *',
                hintText: '••••••',
                prefixIcon: const Icon(Icons.password_rounded, size: 19),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                  ),
                  onPressed: () => setDlg(() => obscure = !obscure),
                ),
                errorText: err,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final pwd = pwdCtrl.text.trim();
              if (pwd.length != 6) {
                setDlg(() => err = 'সঠিক ৬ সংখ্যার পাসওয়ার্ড দিন');
                return;
              }
              Navigator.pop(ctx, true);
            },
            icon: const Icon(Icons.verified_user_outlined, size: 17),
            label: const Text('ভেরিফাই করুন'),
            style: ElevatedButton.styleFrom(
              backgroundColor: PartnerTheme.primaryBlue,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    ),
  );
  pwdCtrl.dispose();
  return ok == true;
}
