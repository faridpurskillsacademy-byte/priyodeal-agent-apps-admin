import 'dart:io';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';

/// Full-page Staff & Role Access (ERP) management screen accessible from Profile Tab.
/// Allows viewing all staff, adding new staff, and editing any staff member's
/// role & granular module permissions.
class StaffRolesScreen extends StatefulWidget {
  const StaffRolesScreen({super.key});

  @override
  State<StaffRolesScreen> createState() => _StaffRolesScreenState();
}

class _StaffRolesScreenState extends State<StaffRolesScreen> {
  Future<void> _openEditor({StaffMember? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _StaffRoleEditorPage(existing: existing),
      ),
    );
    if (saved == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final list = PartnerFinanceService.staffMembers;

    return Scaffold(
      appBar: AppBar(
        title: const Text('কর্মচারী ও রোল অ্যাক্সেস (ERP)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      ),
      body: list.isEmpty
          ? Center(
              child: Text('কোনো কর্মচারী যুক্ত করা হয়নি', style: TextStyle(color: mutedCol)),
            )
          : ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 90),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final s = list[i];
                final hasPhoto = s.avatarPath != null &&
                    s.avatarPath!.isNotEmpty &&
                    File(s.avatarPath!).existsSync();
                final isOwner = s.role.toLowerCase() == 'owner';

                return Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderCol),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _openEditor(existing: s),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: (isOwner
                                    ? PartnerTheme.primaryIndigo
                                    : PartnerTheme.primaryBlue)
                                .withValues(alpha: 0.14),
                            backgroundImage:
                                hasPhoto ? FileImage(File(s.avatarPath!)) : null,
                            child: hasPhoto
                                ? null
                                : Text(
                                    s.name.isNotEmpty ? s.name[0] : 'ক',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: isOwner
                                          ? PartnerTheme.primaryIndigo
                                          : PartnerTheme.primaryBlue,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        s.name,
                                        style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (isOwner
                                                ? PartnerTheme.primaryIndigo
                                                : PartnerTheme.primaryEmerald)
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        s.role,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: isOwner
                                              ? PartnerTheme.primaryIndigo
                                              : PartnerTheme.primaryEmerald,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  s.permissionsSummary,
                                  style: TextStyle(fontSize: 11.5, color: mutedCol),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.edit_outlined,
                                    size: 14, color: PartnerTheme.primaryBlue),
                                SizedBox(width: 4),
                                Text(
                                  'এডিট',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        backgroundColor: PartnerTheme.primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('নতুন কর্মচারী', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }
}

class _StaffRoleEditorPage extends StatefulWidget {
  final StaffMember? existing;

  const _StaffRoleEditorPage({this.existing});

  @override
  State<_StaffRoleEditorPage> createState() => _StaffRoleEditorPageState();
}

class _StaffRoleEditorPageState extends State<_StaffRoleEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  String _role = 'Salesman';
  final Set<String> _selectedPerms = {};
  bool _saving = false;

  static const List<String> _roles = [
    'Owner',
    'Manager',
    'Salesman',
    'Store Keeper',
    'Accountant',
    'Delivery',
  ];

  static const List<({String label, String sub, IconData icon})> _allPermissions = [
    (label: 'POS বিক্রি', sub: 'পণ্য বিক্রি ও বিল রসিদ তৈরি', icon: Icons.point_of_sale_rounded),
    (label: 'পণ্য ক্রয়', sub: 'সাপ্লায়ার থেকে পণ্য ক্রয় ও স্টক যোগ', icon: Icons.shopping_bag_outlined),
    (label: 'দোকান খরচ', sub: 'দৈনিক খরচ যুক্ত ও এডিট', icon: Icons.receipt_long_outlined),
    (label: 'পণ্য ও স্টক', sub: 'স্টক দেখা, নতুন পণ্য যোগ ও আপডেট', icon: Icons.inventory_2_outlined),
    (label: 'সদস্য ও বাকি আদায়', sub: 'কাস্টমার/সাপ্লায়ার বাকি হিসাব', icon: Icons.people_outline_rounded),
    (label: 'দৈনিক লেনদেন', sub: 'সকল লেনদেন ও ক্যাশবুক দেখা', icon: Icons.menu_book_rounded),
    (label: 'লাভ-লোকসান ও ভ্যাট', sub: 'আর্থিক রিপোর্ট ও লাভ-ক্ষতি দেখা', icon: Icons.bar_chart_rounded),
    (label: 'ব্যাংক ও ফান্ড ট্রান্সফার', sub: 'ক্যাশ, ব্যাংক ও MFS ব্যালেন্স', icon: Icons.account_balance_outlined),
    (label: 'বারকোড রিপোর্ট', sub: 'বারকোড প্রিন্ট ও স্ক্যান', icon: Icons.qr_code_2_rounded),
  ];

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _nameCtrl.text = ex.name;
      if (_roles.contains(ex.role)) _role = ex.role;
      for (final p in _allPermissions) {
        if (ex.permissionsSummary.contains(p.label) ||
            ex.permissionsSummary.contains('সব') ||
            ex.role == 'Owner') {
          _selectedPerms.add(p.label);
        }
      }
      if (_selectedPerms.isEmpty) {
        _applyDefaultForRole(_role);
      }
    } else {
      _applyDefaultForRole(_role);
    }
  }

  void _applyDefaultForRole(String role) {
    _selectedPerms.clear();
    switch (role) {
      case 'Owner':
        _selectedPerms.addAll(_allPermissions.map((e) => e.label));
        break;
      case 'Manager':
        _selectedPerms.addAll([
          'POS বিক্রি',
          'পণ্য ক্রয়',
          'দোকান খরচ',
          'পণ্য ও স্টক',
          'সদস্য ও বাকি আদায়',
          'দৈনিক লেনদেন',
          'বারকোড রিপোর্ট',
        ]);
        break;
      case 'Store Keeper':
        _selectedPerms.addAll(['পণ্য ক্রয়', 'পণ্য ও স্টক', 'বারকোড রিপোর্ট']);
        break;
      case 'Accountant':
        _selectedPerms.addAll([
          'দোকান খরচ',
          'দৈনিক লেনদেন',
          'লাভ-লোকসান ও ভ্যাট',
          'ব্যাংক ও ফান্ড ট্রান্সফার',
        ]);
        break;
      default:
        _selectedPerms.addAll(['POS বিক্রি', 'সদস্য ও বাকি আদায়', 'বারকোড রিপোর্ট']);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final summary = _selectedPerms.length == _allPermissions.length
        ? 'সব মডিউল অ্যাক্সেস (পূর্ণ নিয়ন্ত্রণ)'
        : (_selectedPerms.isEmpty ? 'সীমিত অ্যাক্সেস' : _selectedPerms.join(' • '));

    bool ok;
    if (widget.existing != null) {
      ok = await PartnerFinanceService.updateStaffMember(
        staffId: widget.existing!.id,
        name: _nameCtrl.text.trim(),
        role: _role,
        permissionsSummary: summary,
        avatarPath: widget.existing!.avatarPath,
      );
    } else {
      ok = await PartnerFinanceService.addStaffMember(
        name: _nameCtrl.text.trim(),
        role: _role,
        permissionsSummary: summary,
      );
    }

    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark ? const Color(0xFF23304A) : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing != null ? 'রোল ও অ্যাক্সেস এডিট' : 'নতুন কর্মচারী ও রোল',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 34),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Name & Role Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'কর্মচারীর নাম *',
                        prefixIcon: const Icon(Icons.person_outline_rounded, size: 19),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'নাম লিখুন' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _role,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'পদবী / রোল',
                        prefixIcon: const Icon(Icons.badge_outlined, size: 19),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      items: _roles
                          .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _role = v;
                            _applyDefaultForRole(v);
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Granular Access Permissions Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'অ্যাক্সেস অনুমতি নির্ধারণ করুন',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        if (_selectedPerms.length == _allPermissions.length) {
                          _selectedPerms.clear();
                        } else {
                          _selectedPerms.addAll(_allPermissions.map((e) => e.label));
                        }
                      });
                    },
                    child: Text(
                      _selectedPerms.length == _allPermissions.length
                          ? 'সব বন্ধ করুন'
                          : 'সব চালু করুন',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),

              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderCol),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: _allPermissions.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final perm = entry.value;
                      final enabled = _selectedPerms.contains(perm.label);
                      return Column(
                        children: [
                          if (idx > 0) Divider(height: 1, color: borderCol),
                          SwitchListTile(
                            dense: true,
                            secondary: Icon(
                              perm.icon,
                              size: 20,
                              color: enabled ? PartnerTheme.primaryBlue : mutedCol,
                            ),
                            title: Text(
                              perm.label,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              perm.sub,
                              style: TextStyle(fontSize: 11, color: mutedCol),
                            ),
                            value: enabled,
                            onChanged: (v) {
                              setState(() {
                                if (v) {
                                  _selectedPerms.add(perm.label);
                                } else {
                                  _selectedPerms.remove(perm.label);
                                }
                              });
                            },
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A3D7A),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: Text(
                  widget.existing != null ? 'আপডেট' : 'সংরক্ষণ করুন',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
