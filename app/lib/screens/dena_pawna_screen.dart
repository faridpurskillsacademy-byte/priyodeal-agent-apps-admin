import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/finance_service.dart';
import '../theme/app_theme.dart';
import 'party_history_screen.dart';

class DenaPawnaScreen extends StatefulWidget {
  final int initialTab;
  final bool openGroupSmsMode;

  const DenaPawnaScreen({
    super.key,
    this.initialTab = 0,
    this.openGroupSmsMode = false,
  });

  @override
  State<DenaPawnaScreen> createState() => _DenaPawnaScreenState();
}

class _DenaPawnaScreenState extends State<DenaPawnaScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _groupSelectMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _groupSelectMode = widget.openGroupSmsMode;
    if (_groupSelectMode) {
      for (final p in PartnerFinanceService.parties.where(
        (p) => p.type == 'customer' && p.dueBalance > 0,
      )) {
        _selectedIds.add(p.id);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAddMemberPage() async {
    final defaultType = _tabController.index == 0
        ? 'customer'
        : (_tabController.index == 1 ? 'supplier' : 'employee');
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddMemberScreen(initialType: defaultType),
      ),
    );
    if (added == true && mounted) setState(() {});
  }

  void _settlePayment(BusinessParty party, bool isSupplier) {
    final amtCtrl = TextEditingController(
      text: party.dueBalance.abs().toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          isSupplier ? '${party.name}-কে পরিশোধ' : '${party.name}-এর থেকে আদায়',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: amtCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'টাকার পরিমাণ (৳)',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              final ok = await PartnerFinanceService.recordDuePayment(
                partyId: party.id,
                amount: amt,
                isSupplierPayment: isSupplier,
              );
              if (ok && ctx.mounted) {
                Navigator.pop(ctx);
                setState(() {});
              }
            },
            child: const Text('নিশ্চিত'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qLow = _searchQuery.toLowerCase();
    final customers = PartnerFinanceService.parties
        .where(
          (p) =>
              p.type == 'customer' &&
              (p.name.toLowerCase().contains(qLow) ||
                  p.phone.contains(_searchQuery)),
        )
        .toList();
    final suppliers = PartnerFinanceService.parties
        .where(
          (p) =>
              p.type == 'supplier' &&
              (p.name.toLowerCase().contains(qLow) ||
                  p.phone.contains(_searchQuery)),
        )
        .toList();
    final employees = PartnerFinanceService.staffMembers
        .where(
          (s) =>
              s.name.toLowerCase().contains(qLow) ||
              s.role.toLowerCase().contains(qLow),
        )
        .toList();

    final fabLabel = _tabController.index == 0
        ? 'নতুন কাস্টমার'
        : (_tabController.index == 1 ? 'নতুন সাপ্লায়ার' : 'নতুন কর্মচারী');

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'সদস্য লিস্ট',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_tabController.index == 0)
            IconButton(
              icon: Icon(
                _groupSelectMode ? Icons.check_box : Icons.campaign_rounded,
                color: PartnerTheme.dangerRose,
              ),
              tooltip: 'গ্রুপ তাগাদা',
              onPressed: () =>
                  setState(() => _groupSelectMode = !_groupSelectMode),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: PartnerTheme.primaryIndigo,
          indicatorColor: PartnerTheme.primaryIndigo,
          labelStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
          tabs: [
            Tab(
              text:
                  'কাস্টমার (${PartnerFinanceService.toBn(customers.length)})',
            ),
            Tab(
              text:
                  'সাপ্লায়ার (${PartnerFinanceService.toBn(suppliers.length)})',
            ),
            Tab(
              text:
                  'কর্মচারী (${PartnerFinanceService.toBn(employees.length)})',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'নাম বা মোবাইল দিয়ে খুঁজুন...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (_groupSelectMode && _tabController.index == 0) ...[
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'SMS পাঠানোর API এখনো আসেনি (API pending)',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: Text(
                      'নির্বাচিত (${PartnerFinanceService.toBn(_selectedIds.length)}) জনে গ্রুপ তাগাদা SMS পাঠান',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PartnerTheme.dangerRose,
                      minimumSize: const Size.fromHeight(40),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPartyList(customers, false),
                _buildPartyList(suppliers, true),
                _buildEmployeeList(employees),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddMemberPage,
        backgroundColor: PartnerTheme.primaryIndigo,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(
          fabLabel,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _buildPartyList(List<BusinessParty> list, bool isSupplier) {
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final p = list[i];
        final due = p.dueBalance.abs();
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PartyHistoryScreen(party: p)),
              );
              if (mounted) setState(() {});
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  if (_groupSelectMode && !isSupplier)
                    Checkbox(
                      value: _selectedIds.contains(p.id),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selectedIds.add(p.id);
                          } else {
                            _selectedIds.remove(p.id);
                          }
                        });
                      },
                    ),
                  CircleAvatar(
                    backgroundColor:
                        (isSupplier
                                ? const Color(0xFF0284C7)
                                : PartnerTheme.primaryIndigo)
                            .withValues(alpha: 0.12),
                    backgroundImage:
                        (p.avatarPath != null && p.avatarPath!.isNotEmpty)
                        ? FileImage(File(p.avatarPath!))
                        : null,
                    child: (p.avatarPath != null && p.avatarPath!.isNotEmpty)
                        ? null
                        : Text(
                            p.name.isNotEmpty ? p.name[0] : 'স',
                            style: TextStyle(
                              color: isSupplier
                                  ? const Color(0xFF0284C7)
                                  : PartnerTheme.primaryIndigo,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          p.phone,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        PartnerFinanceService.formatTaka(due),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: isSupplier
                              ? const Color(0xFF0284C7)
                              : PartnerTheme.dangerRose,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          InkWell(
                            onTap: () async {
                              final updated = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AddMemberScreen(
                                    initialType: p.type,
                                    existingParty: p,
                                  ),
                                ),
                              );
                              if (updated == true && mounted) setState(() {});
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: PartnerTheme.primaryBlue.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 11,
                                    color: PartnerTheme.primaryBlue,
                                  ),
                                  SizedBox(width: 2),
                                  Text(
                                    'এডিট',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: PartnerTheme.primaryBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (due > 0) ...[
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () => _settlePayment(p, isSupplier),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.primaryEmerald.withValues(
                                    alpha: 0.15,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isSupplier ? 'পরিশোধ' : 'আদায়',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: PartnerTheme.primaryEmerald,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (!isSupplier && due > 0) ...[
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'SMS পাঠানোর API এখনো আসেনি (API pending)',
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: PartnerTheme.warningAmber.withValues(
                                    alpha: 0.16,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'তাগাদা',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFB45309),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmployeeList(List<StaffMember> list) {
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'কোনো কর্মচারী পাওয়া যায়নি',
          style: TextStyle(fontSize: 13, color: Colors.grey),
        ),
      );
    }
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final s = list[i];
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EmployeePaymentScreen(employee: s),
                ),
              );
              if (mounted) setState(() {});
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: PartnerTheme.primaryEmerald.withValues(
                      alpha: 0.14,
                    ),
                    backgroundImage:
                        (s.avatarPath != null && s.avatarPath!.isNotEmpty)
                        ? FileImage(File(s.avatarPath!))
                        : null,
                    child: (s.avatarPath != null && s.avatarPath!.isNotEmpty)
                        ? null
                        : Text(
                            s.name.isNotEmpty ? s.name[0] : 'ক',
                            style: const TextStyle(
                              color: PartnerTheme.primaryEmerald,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.permissionsSummary,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PartnerTheme.primaryEmerald.withValues(
                        alpha: 0.12,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      s.role,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: PartnerTheme.primaryEmerald,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () async {
                      final updated = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddMemberScreen(
                            initialType: 'employee',
                            existingEmployee: s,
                          ),
                        ),
                      );
                      if (updated == true && mounted) setState(() {});
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: PartnerTheme.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: PartnerTheme.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Colors.grey,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-Screen Add Member Page (কাস্টমার / সাপ্লায়ার / কর্মচারী)
// ─────────────────────────────────────────────────────────────────────────────
class AddMemberScreen extends StatefulWidget {
  final String initialType; // 'customer' | 'supplier' | 'employee'
  final BusinessParty? existingParty;
  final StaffMember? existingEmployee;

  const AddMemberScreen({
    super.key,
    this.initialType = 'customer',
    this.existingParty,
    this.existingEmployee,
  });

  bool get isEditMode => existingParty != null || existingEmployee != null;

  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _contactPersonCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _salaryCtrl = TextEditingController();
  final _amtCtrl = TextEditingController(text: '0');

  late String _type;
  String _empRole = 'Salesman';
  String? _avatarPath;
  bool _saving = false;

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 800,
      );
      if (picked != null && mounted) {
        setState(() => _avatarPath = picked.path);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('ছবি নেওয়া যায়নি')));
      }
    }
  }

  void _showPhotoPickerSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'প্রোফাইল ছবি যুক্ত করুন',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickPhoto(ImageSource.camera);
                    },
                    icon: const Icon(Icons.camera_alt_rounded),
                    label: const Text('ছবি তুলুন'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickPhoto(ImageSource.gallery);
                    },
                    icon: const Icon(Icons.photo_library_rounded),
                    label: const Text('গ্যালারি'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const List<String> _roles = [
    'Salesman',
    'Manager',
    'Store Keeper',
    'Accountant',
    'Delivery',
  ];

  @override
  void initState() {
    super.initState();
    _type = widget.existingEmployee != null
        ? 'employee'
        : (widget.existingParty?.type ?? widget.initialType);

    if (widget.existingParty != null) {
      final p = widget.existingParty!;
      _avatarPath = p.avatarPath;
      _addressCtrl.text = p.address ?? '';
      _amtCtrl.text = p.dueBalance.abs().toStringAsFixed(0);
      // Extract 11-digit phone if embedded in phone metadata
      final phoneMatch = RegExp(r'01\d{9}').firstMatch(p.phone);
      _phoneCtrl.text =
          phoneMatch?.group(0) ?? p.phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (_phoneCtrl.text.length > 11) {
        _phoneCtrl.text = _phoneCtrl.text.substring(0, 11);
      }

      if (p.type == 'supplier') {
        final parenMatch = RegExp(r'^(.*?)\s*\((.*?)\)$')
            .firstMatch(p.name.trim());
        if (parenMatch != null) {
          _companyCtrl.text = parenMatch.group(1)?.trim() ?? '';
          _nameCtrl.text = parenMatch.group(2)?.trim() ?? '';
        } else {
          _companyCtrl.text = p.name;
        }
        final repMatch = RegExp(r'প্রতিনিধি:\s*([^•]+)').firstMatch(p.phone);
        if (repMatch != null) {
          _contactPersonCtrl.text = repMatch.group(1)?.trim() ?? '';
        }
      } else {
        _nameCtrl.text = p.name;
      }
    } else if (widget.existingEmployee != null) {
      final s = widget.existingEmployee!;
      _nameCtrl.text = s.name;
      _avatarPath = s.avatarPath;
      if (_roles.contains(s.role)) {
        _empRole = s.role;
      }
      final phoneMatch = RegExp(r'01\d{9}').firstMatch(s.permissionsSummary);
      if (phoneMatch != null) _phoneCtrl.text = phoneMatch.group(0)!;
      final addrMatch = RegExp(r'ঠিকানা:\s*([^•]+)')
          .firstMatch(s.permissionsSummary);
      if (addrMatch != null)
        _addressCtrl.text = addrMatch.group(1)?.trim() ?? '';
      final salMatch = RegExp(r'স্যালারি:\s*৳?\s*([0-9০-৯,]+)')
          .firstMatch(s.permissionsSummary);
      if (salMatch != null) {
        const bn = '০১২৩৪৫৬৭৮৯';
        final rawSal = salMatch.group(1)!.replaceAll(',', '').split('').map((
          ch,
        ) {
          final i = bn.indexOf(ch);
          return i != -1 ? i.toString() : ch;
        }).join();
        _salaryCtrl.text = rawSal;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _companyCtrl.dispose();
    _contactPersonCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _salaryCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final rawName = _nameCtrl.text.trim();
    final company = _companyCtrl.text.trim();
    final contactPerson = _contactPersonCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final addr = _addressCtrl.text.trim();
    var ok = false;

    if (_type == 'employee') {
      final salaryVal = double.tryParse(_salaryCtrl.text.trim()) ?? 0;
      final metaParts = [
        'ফোন: $phone',
        if (addr.isNotEmpty) 'ঠিকানা: $addr',
        if (salaryVal > 0)
          'স্যালারি: ${PartnerFinanceService.formatTaka(salaryVal)}',
      ];
      if (widget.existingEmployee != null) {
        ok = await PartnerFinanceService.updateStaffMember(
          staffId: widget.existingEmployee!.id,
          name: rawName,
          role: _empRole,
          permissionsSummary: metaParts.join(' • '),
          avatarPath: _avatarPath,
          phone: phone,
          salary: salaryVal,
        );
      } else {
        ok = await PartnerFinanceService.addStaffMember(
          name: rawName,
          role: _empRole,
          permissionsSummary: metaParts.join(' • '),
          phone: phone,
          salary: salaryVal,
        );
      }
    } else if (_type == 'supplier') {
      final displayName = company.isNotEmpty && rawName.isNotEmpty
          ? '$company ($rawName)'
          : (company.isNotEmpty ? company : rawName);
      final dueVal = double.tryParse(_amtCtrl.text.trim()) ?? 0;
      if (widget.existingParty != null) {
        ok = await PartnerFinanceService.updateParty(
          partyId: widget.existingParty!.id,
          name: displayName,
          phone: phone,
          address: [
            addr,
            if (contactPerson.isNotEmpty) 'প্রতিনিধি: $contactPerson',
          ].where((e) => e.isNotEmpty).join(' • '),
          avatarPath: _avatarPath,
          dueBalance: -dueVal.abs(),
        );
      } else {
        ok = await PartnerFinanceService.addParty(
          type: 'supplier',
          name: displayName,
          phone: phone,
          address: [
            addr,
            if (contactPerson.isNotEmpty) 'প্রতিনিধি: $contactPerson',
          ].where((e) => e.isNotEmpty).join(' • '),
          avatarPath: _avatarPath,
          openingDue: dueVal,
        );
      }
    } else {
      final dueVal = double.tryParse(_amtCtrl.text.trim()) ?? 0;
      if (widget.existingParty != null) {
        ok = await PartnerFinanceService.updateParty(
          partyId: widget.existingParty!.id,
          name: rawName,
          phone: phone,
          address: addr.isNotEmpty ? addr : null,
          avatarPath: _avatarPath,
          dueBalance: dueVal.abs(),
        );
      } else {
        ok = await PartnerFinanceService.addParty(
          type: _type,
          name: rawName,
          phone: phone,
          address: addr.isNotEmpty ? addr : null,
          avatarPath: _avatarPath,
          openingDue: dueVal,
        );
      }
    }

    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return; // error already shown; do not pop as saved
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final surfaceBg = isDark
        ? const Color(0xFF0D1526)
        : const Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        title: Text(
          widget.isEditMode ? 'সদস্যের তথ্য এডিট করুন' : 'নতুন সদস্য যোগ করুন',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Centered Member Photo Picker (Customer / Supplier / Employee)
              Center(
                child: GestureDetector(
                  onTap: _showPhotoPickerSheet,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: PartnerTheme.primaryIndigo.withValues(
                          alpha: 0.12,
                        ),
                        backgroundImage: _avatarPath != null
                            ? FileImage(File(_avatarPath!))
                            : null,
                        child: _avatarPath == null
                            ? const Icon(
                                Icons.add_a_photo_rounded,
                                size: 30,
                                color: PartnerTheme.primaryIndigo,
                              )
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: PartnerTheme.primaryIndigo,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: _showPhotoPickerSheet,
                  child: Text(
                    _avatarPath != null
                        ? 'ছবি পরিবর্তন করুন'
                        : 'ছবি যুক্ত করুন (ঐচ্ছিক)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Member Type Dropdown (only when adding a new member)
              if (!widget.isEditMode) ...[
                Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: DropdownButtonFormField<String>(
                    initialValue: _type,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'সদস্যের ধরন',
                      prefixIcon: Icon(Icons.groups_outlined, size: 18),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'customer',
                        child: Text('কাস্টমার'),
                      ),
                      DropdownMenuItem(
                        value: 'supplier',
                        child: Text('সাপ্লায়ার'),
                      ),
                      DropdownMenuItem(
                        value: 'employee',
                        child: Text('কর্মচারী'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _type = v);
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Identity & Contact Card
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    if (_type == 'supplier') ...[
                      TextFormField(
                        controller: _companyCtrl,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'প্রতিষ্ঠানের নাম *',
                          prefixIcon: Icon(
                            Icons.store_mall_directory_outlined,
                            size: 18,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        validator: (v) =>
                            (_type == 'supplier' &&
                                (v == null || v.trim().isEmpty) &&
                                _nameCtrl.text.trim().isEmpty)
                            ? 'প্রতিষ্ঠান বা সাপ্লায়ারের নাম দিন'
                            : null,
                      ),
                      Divider(height: 1, color: borderCol),
                    ],
                    TextFormField(
                      controller: _nameCtrl,
                      autofocus: _type != 'supplier',
                      decoration: InputDecoration(
                        labelText: _type == 'supplier'
                            ? 'সাপ্লায়ারের নাম'
                            : 'নাম *',
                        prefixIcon: const Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      validator: (v) =>
                          (_type != 'supplier' &&
                              (v == null || v.trim().isEmpty))
                          ? 'নাম লিখুন'
                          : null,
                    ),
                    Divider(height: 1, color: borderCol),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'মোবাইল নম্বর (১১ ডিজিট)',
                        prefixIcon: Icon(Icons.phone_outlined, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: borderCol),
                    TextFormField(
                      controller: _addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ঠিকানা',
                        prefixIcon: Icon(Icons.location_on_outlined, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Opening Due (for customer/supplier) OR Role Dropdown (for employee)
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: _type == 'employee'
                    ? Column(
                        children: [
                          TextFormField(
                            controller: _salaryCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'মাসিক স্যালারি (৳)',
                              prefixIcon: Icon(
                                Icons.payments_outlined,
                                size: 18,
                              ),
                              prefixText: '৳ ',
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                          ),
                          Divider(height: 1, color: borderCol),
                          DropdownButtonFormField<String>(
                            initialValue: _empRole,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'পদবী',
                              prefixIcon: Icon(Icons.badge_outlined, size: 18),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                            items: _roles
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(r),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _empRole = v);
                            },
                          ),
                        ],
                      )
                    : TextFormField(
                        controller: _amtCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'পূর্বের বাকি / জের (৳)',
                          prefixIcon: Icon(Icons.payments_outlined, size: 18),
                          prefixText: '৳ ',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 28),

              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded, size: 20),
                label: Text(
                  widget.isEditMode ? 'আপডেট' : 'সংরক্ষণ করুন',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PartnerTheme.primaryIndigo,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-Screen Employee Payment & Report Page (কর্মচারী বেতন ও পেমেন্ট হিস্ট্রি)
// ─────────────────────────────────────────────────────────────────────────────
class EmployeePaymentScreen extends StatefulWidget {
  final StaffMember employee;

  const EmployeePaymentScreen({super.key, required this.employee});

  @override
  State<EmployeePaymentScreen> createState() => _EmployeePaymentScreenState();
}

class _EmployeePaymentScreenState extends State<EmployeePaymentScreen> {
  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _accType = 'cash';
  bool _showHistory = false; // Hidden by default; revealed on tapping রিপোর্ট
  bool _saving = false;

  @override
  void dispose() {
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  List<LedgerTransaction> get _employeePayments {
    final nameLow = widget.employee.name.toLowerCase();
    return PartnerFinanceService.transactions.where((t) {
      return t.customerName.toLowerCase().contains(nameLow) ||
          t.note.toLowerCase().contains(nameLow);
    }).toList();
  }

  Future<void> _payEmployee() async {
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (amt <= 0) return;

    setState(() => _saving = true);
    final note = _noteCtrl.text.trim();
    final ok = await PartnerFinanceService.addExpense(
      title: '${widget.employee.name} (বেতন/পেমেন্ট)',
      amount: amt,
      accountType: _accType,
      note: note.isEmpty
          ? 'কর্মচারী বেতন/পেমেন্ট: ${widget.employee.name}'
          : note,
    );

    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return;
    }
    _amtCtrl.clear();
    _noteCtrl.clear();
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${widget.employee.name}-কে ${PartnerFinanceService.formatTaka(amt)} পেমেন্ট সংরক্ষণ হয়েছে!',
        ),
        backgroundColor: PartnerTheme.primaryEmerald,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).cardTheme.color ?? Colors.white;
    final borderCol = isDark
        ? const Color(0xFF23304A)
        : const Color(0xFFE6EBF4);
    final mutedCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final surfaceBg = isDark
        ? const Color(0xFF0D1526)
        : const Color(0xFFF5F7FB);

    final history = _employeePayments;
    final totalPaid = history.fold(0.0, (s, t) => s + t.amount);
    final amtVal = double.tryParse(_amtCtrl.text.trim()) ?? 0;

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.employee.name,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              widget.employee.role,
              style: TextStyle(fontSize: 11, color: mutedCol),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              onPressed: () => setState(() => _showHistory = !_showHistory),
              icon: Icon(
                _showHistory
                    ? Icons.visibility_off_outlined
                    : Icons.assessment_outlined,
                size: 17,
                color: PartnerTheme.primaryIndigo,
              ),
              label: const Text(
                'রিপোর্ট',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: PartnerTheme.primaryIndigo,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: PartnerTheme.primaryIndigo.withValues(
                  alpha: 0.1,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              children: [
                // Summary Strip
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'মোট পেমেন্ট করা হয়েছে',
                            style: TextStyle(
                              fontSize: 11,
                              color: mutedCol,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            PartnerFinanceService.formatTaka(totalPaid),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: PartnerTheme.primaryEmerald,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: PartnerTheme.primaryIndigo.withValues(
                            alpha: 0.1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${PartnerFinanceService.toBn(history.length)}টি পেমেন্ট',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: PartnerTheme.primaryIndigo,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Payment Entry Box
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _amtCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: 'পেমেন্ট পরিমাণ (৳)',
                                prefixText: '৳ ',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _accType,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'মাধ্যম',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'cash',
                                  child: Text(
                                    'ক্যাশ',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'bank',
                                  child: Text(
                                    'ব্যাংক',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'mfs',
                                  child: Text(
                                    'বিকাশ / নগদ',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _accType = v);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _noteCtrl,
                        decoration: InputDecoration(
                          labelText: 'বিবরণ (যেমন: ডিসেম্বর মাসের বেতন)',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: (!_saving && amtVal > 0)
                              ? _payEmployee
                              : null,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text(
                            'পেমেন্ট নিশ্চিত করুন',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: PartnerTheme.primaryEmerald,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Employee Payment History (Hidden by default; shown on tapping রিপোর্ট)
          Expanded(
            child: !_showHistory
                ? Center(
                    child: TextButton.icon(
                      onPressed: () => setState(() => _showHistory = true),
                      icon: Icon(
                        Icons.assessment_outlined,
                        size: 18,
                        color: mutedCol,
                      ),
                      label: Text(
                        'পেমেন্ট হিস্ট্রি দেখতে উপরের রিপোর্টে ট্যাপ করুন',
                        style: TextStyle(
                          fontSize: 12,
                          color: mutedCol,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : history.isEmpty
                ? Center(
                    child: Text(
                      'এখনো কোনো পেমেন্ট করা হয়নি',
                      style: TextStyle(fontSize: 12.5, color: mutedCol),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final t = history[i];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 17,
                              backgroundColor: PartnerTheme.primaryEmerald
                                  .withValues(alpha: 0.14),
                              child: const Icon(
                                Icons.payments_outlined,
                                size: 16,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.note,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${PartnerFinanceService.formatBnDateTime(t.timestamp)} • ${PartnerFinanceService.accountTypeLabel(t.accountType)}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              PartnerFinanceService.formatTaka(t.amount),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: PartnerTheme.primaryEmerald,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
