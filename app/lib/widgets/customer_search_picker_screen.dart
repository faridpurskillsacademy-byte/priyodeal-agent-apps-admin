import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

/// Full-screen, full-width customer search & selection interface with
/// live top-match ranking and direct Phonebook (Contacts) import.
class CustomerSearchPickerScreen extends StatefulWidget {
  final String selectedCustomerId;

  const CustomerSearchPickerScreen({
    super.key,
    required this.selectedCustomerId,
  });

  @override
  State<CustomerSearchPickerScreen> createState() => _CustomerSearchPickerScreenState();
}

class _CustomerSearchPickerScreenState extends State<CustomerSearchPickerScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _importingContact = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Normalizes any phone string (e.g. "+880 1712-345678") to 11-digit BD format.
  String _normalizeBdPhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('880') && digits.length >= 13) {
      digits = '0${digits.substring(3)}';
    } else if (digits.startsWith('88') && digits.length >= 13) {
      digits = digits.substring(2);
    }
    if (digits.length > 11) {
      digits = digits.substring(digits.length - 11);
    }
    return digits;
  }

  /// Ranks customers so exact/prefix matches appear at the very top.
  List<BusinessParty> _rankedCustomers(String query) {
    final all = PartnerFinanceService.parties.where((p) => p.type == 'customer').toList();
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;

    final startsWithMatches = <BusinessParty>[];
    final containsMatches = <BusinessParty>[];

    for (final c in all) {
      final nameLower = c.name.toLowerCase();
      final phoneLower = c.phone.toLowerCase();
      if (nameLower.startsWith(q) || phoneLower.startsWith(q)) {
        startsWithMatches.add(c);
      } else if (nameLower.contains(q) || phoneLower.contains(q)) {
        containsMatches.add(c);
      }
    }
    return [...startsWithMatches, ...containsMatches];
  }

  Future<void> _importFromPhonebook() async {
    if (_importingContact) return;
    setState(() => _importingContact = true);
    try {
      var hasPerm = await FlutterContacts.permissions.has(PermissionType.read);
      if (!hasPerm) {
        final status = await FlutterContacts.permissions.request(PermissionType.read);
        hasPerm = status == PermissionStatus.granted || status == PermissionStatus.limited;
      }
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ফোনবুক অ্যাক্সেস অনুমতি দেওয়া হয়নি'),
              backgroundColor: PartnerTheme.dangerRose,
            ),
          );
        }
        return;
      }

      final picked = await FlutterContacts.native.showPicker(
        properties: {ContactProperty.phone},
      );
      if (picked == null || !mounted) return;

      final pickedName = (picked.displayName ?? '').trim();
      final rawPhone = picked.phones.isNotEmpty ? picked.phones.first.number : '';
      final normalizedPhone = _normalizeBdPhone(rawPhone);

      // If a customer with the same 11-digit phone already exists, select them directly
      if (normalizedPhone.length == 11) {
        final existingIdx = PartnerFinanceService.parties.indexWhere(
          (p) => p.type == 'customer' && _normalizeBdPhone(p.phone) == normalizedPhone,
        );
        if (existingIdx != -1 && mounted) {
          final existing = PartnerFinanceService.parties[existingIdx];
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${existing.name} আগে থেকেই তালিকায় আছে — নির্বাচন করা হলো'),
              backgroundColor: PartnerTheme.primaryBlue,
            ),
          );
          Navigator.pop(context, existing.id);
          return;
        }
      }

      await _showAddCustomerDialog(
        initialName: pickedName,
        initialPhone: normalizedPhone,
        fromPhonebook: true,
      );
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('এই ডিভাইসে ফোনবুক পিকার পাওয়া যায়নি — ম্যানুয়ালি যোগ করুন'),
            backgroundColor: PartnerTheme.warningAmber,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ফোনবুক থেকে কন্টাক্ট আনা যায়নি'),
            backgroundColor: PartnerTheme.dangerRose,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _importingContact = false);
    }
  }

  Future<void> _showAddCustomerDialog({
    String initialName = '',
    String initialPhone = '',
    bool fromPhonebook = false,
  }) async {
    final nameCtrl = TextEditingController(text: initialName);
    final phoneCtrl = TextEditingController(text: initialPhone);
    String? savedId;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(
              fromPhonebook ? Icons.contacts_rounded : Icons.person_add_alt_1_rounded,
              color: PartnerTheme.primaryBlue,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              fromPhonebook ? 'ফোনবুক থেকে নতুন কাস্টমার' : 'নতুন কাস্টমার যোগ',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: initialName.isEmpty,
              decoration: const InputDecoration(
                labelText: 'কাস্টমারের নাম *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              decoration: const InputDecoration(
                labelText: 'মোবাইল নম্বর (১১ ডিজিট)',
                hintText: '01XXXXXXXXX',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () async {
              final cname = nameCtrl.text.trim();
              if (cname.isEmpty) return;
              final phone = phoneCtrl.text.trim();
              await PartnerFinanceService.addParty(
                type: 'customer',
                name: cname,
                phone: phone.isEmpty ? '01700000000' : phone,
              );
              final customers = PartnerFinanceService.parties.where((p) => p.type == 'customer').toList();
              if (customers.isNotEmpty) {
                savedId = customers.first.id;
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('যুক্ত ও নির্বাচন'),
          ),
        ],
      ),
    );

    if (savedId != null && mounted) {
      Navigator.pop(context, savedId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final surfaceBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F6FB);
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final query = _searchCtrl.text.trim();
    final matched = _rankedCustomers(query);
    final showWalkIn = query.isEmpty ||
        'সাধারণ ক্রেতা'.contains(query.toLowerCase()) ||
        'walk'.contains(query.toLowerCase());

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            controller: _searchCtrl,
            focusNode: _searchFocus,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              hintText: 'ক্রেতার নাম বা মোবাইল নম্বর খুঁজুন...',
              hintStyle: TextStyle(fontSize: 13.5, color: mutedCol, fontWeight: FontWeight.w500),
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: PartnerTheme.primaryBlue),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
              filled: true,
              fillColor: surfaceBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              isDense: true,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Full-width Quick Action Strip: Phonebook Import + Manual Add
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              color: bg,
              border: Border(bottom: BorderSide(color: borderCol)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _importingContact ? null : _importFromPhonebook,
                    icon: _importingContact
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.contacts_rounded, size: 18, color: PartnerTheme.primaryEmerald),
                    label: const Text(
                      'ফোনবুক থেকে যুক্ত',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: PartnerTheme.primaryEmerald),
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                      side: BorderSide(color: PartnerTheme.primaryEmerald.withValues(alpha: 0.45)),
                      backgroundColor: PartnerTheme.primaryEmerald.withValues(alpha: 0.06),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showAddCustomerDialog(initialName: query),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18, color: PartnerTheme.primaryBlue),
                    label: const Text(
                      'নতুন কাস্টমার',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: PartnerTheme.primaryBlue),
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                      side: BorderSide(color: PartnerTheme.primaryBlue.withValues(alpha: 0.45)),
                      backgroundColor: PartnerTheme.primaryBlue.withValues(alpha: 0.06),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Section Label
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            color: surfaceBg,
            child: Text(
              query.isEmpty
                  ? 'সকল ক্রেতার তালিকা (${PartnerFinanceService.toBn(matched.length + 1)})'
                  : 'সার্চ ফলাফল (${PartnerFinanceService.toBn(matched.length + (showWalkIn ? 1 : 0))})',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedCol),
            ),
          ),

          // Full-Width Customer List (Matching names float to the top!)
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                // When searching, show matched customers FIRST at the very top!
                if (query.isNotEmpty) ...[
                  if (matched.isEmpty && !showWalkIn)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(Icons.person_search_rounded, size: 44, color: mutedCol.withValues(alpha: 0.5)),
                          const SizedBox(height: 10),
                          Text(
                            '"$query" নামে কোনো ক্রেতা পাওয়া যায়নি',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: mutedCol),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _showAddCustomerDialog(initialName: query),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text('"$query" নতুন কাস্টমার হিসেবে যোগ করুন'),
                          ),
                        ],
                      ),
                    ),
                  ...matched.map((c) => _buildCustomerTile(c, borderCol, mutedCol)),
                  if (showWalkIn) _buildWalkInTile(borderCol, mutedCol),
                ] else ...[
                  // When not searching, Walk-in is at top followed by all customers
                  _buildWalkInTile(borderCol, mutedCol),
                  ...matched.map((c) => _buildCustomerTile(c, borderCol, mutedCol)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWalkInTile(Color borderCol, Color mutedCol) {
    final isSelected = widget.selectedCustomerId == 'walking';
    return InkWell(
      onTap: () => Navigator.pop(context, 'walking'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: isSelected ? PartnerTheme.primaryBlue.withValues(alpha: 0.08) : Colors.transparent,
          border: Border(bottom: BorderSide(color: borderCol)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: PartnerTheme.primaryBlue.withValues(alpha: 0.14),
              child: const Icon(Icons.storefront_rounded, size: 20, color: PartnerTheme.primaryBlue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'সাধারণ ক্রেতা',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'নগদ / ওয়াক-ইন ক্রেতা',
                    style: TextStyle(fontSize: 11.5, color: mutedCol),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: PartnerTheme.primaryBlue, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerTile(BusinessParty c, Color borderCol, Color mutedCol) {
    final isSelected = widget.selectedCustomerId == c.id;
    final hasPhoto = c.avatarPath != null && c.avatarPath!.isNotEmpty && File(c.avatarPath!).existsSync();
    return InkWell(
      onTap: () => Navigator.pop(context, c.id),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? PartnerTheme.primaryBlue.withValues(alpha: 0.08) : Colors.transparent,
          border: Border(bottom: BorderSide(color: borderCol)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: PartnerTheme.primaryBlue.withValues(alpha: 0.12),
              backgroundImage: hasPhoto ? FileImage(File(c.avatarPath!)) : null,
              child: hasPhoto
                  ? null
                  : Text(
                      c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
                      style: const TextStyle(fontWeight: FontWeight.w900, color: PartnerTheme.primaryBlue),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.phone,
                    style: TextStyle(fontSize: 11.5, color: mutedCol, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (c.dueBalance > 0)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: PartnerTheme.dangerRose.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'বাকি ${PartnerFinanceService.formatTaka(c.dueBalance)}',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: PartnerTheme.dangerRose),
                ),
              ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: PartnerTheme.primaryBlue, size: 22),
          ],
        ),
      ),
    );
  }
}
