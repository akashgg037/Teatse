import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/gst_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
import 'package:techno_cart/services/api_service.dart';
// ignore: avoid_web_libraries_in_flutter
import 'package:techno_cart/utils/web_stubs.dart';

class CustomerListView extends StatefulWidget {
  const CustomerListView({super.key});

  @override
  State<CustomerListView> createState() => _CustomerListViewState();
}

class _CustomerListViewState extends State<CustomerListView> {
  List<CustomerModel> _all = [];
  List<CustomerModel> _filtered = [];
  bool _loading = true;
  String _selectedFilter = 'All';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(_onSearch);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await CustomerService.getCustomers();
    if (mounted) {
      setState(() {
        _all = data;
        _loading = false;
        _onSearch();
      });
    }
  }

  void _onSearch() {
    final q = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filtered = _all.where((c) {
        final matchesQuery = q.isEmpty ||
            c.name.toLowerCase().contains(q) ||
            c.mobile.contains(q) ||
            (c.gstNumber ?? '').toLowerCase().contains(q) ||
            (c.contactPerson ?? '').toLowerCase().contains(q);

        if (!matchesQuery) return false;

        final typeStr = c.type.toLowerCase().trim();
        if (_selectedFilter == 'Customer') {
          return typeStr == 'customer' || typeStr == 'both' || typeStr.isEmpty;
        } else if (_selectedFilter == 'Supplier') {
          return typeStr == 'supplier' || typeStr == 'both';
        }
        return true;
      }).toList();
    });
  }

  Widget _buildFilterChip(String label) {
    final isSelected = _selectedFilter == label;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? Colors.white : priText,
        ),
      ),
      selected: isSelected,
      selectedColor: pri,
      backgroundColor: priBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: isSelected ? pri : borderColor),
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedFilter = label;
            _onSearch();
          });
        }
      },
    );
  }

  void _showDetail(BuildContext context, CustomerModel c) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 10))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with gradient
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [pri, pri.withOpacity(0.8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50, height: 50,
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: TextWidget(
                        text: _initials(c.name),
                        fontsize: bodyLarge,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: c.name, fontsize: bodyLarge, fontWeight: bold, color: Colors.white),
                          const SizedBox(height: 4),
                          TextWidget(text: 'ID: ${c.customerId}', fontsize: bodySmall, fontWeight: normal, color: Colors.white70),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    ),
                  ],
                ),
              ),
              // Details
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      _infoTile(Icons.person_outline_rounded, 'Contact Person', c.contactPerson ?? '—'),
                      _infoTile(Icons.phone_outlined, 'Mobile Number', c.mobile.isEmpty ? '—' : c.mobile),
                      _infoTile(Icons.email_outlined, 'Email Address', c.email ?? '—'),
                      _infoTile(Icons.location_on_outlined, 'Address', c.address ?? '—'),
                      _infoTile(Icons.receipt_long_outlined, 'GST Number', c.gstNumber ?? '—'),
                      _infoTile(Icons.credit_card_rounded, 'PAN Number', c.panNumber ?? '—'),
                      if ((c.bankName != null && c.bankName!.isNotEmpty) ||
                          (c.bankAccountNo != null && c.bankAccountNo!.isNotEmpty)) ...[
                        const SizedBox(height: 12),
                        const Divider(),
                        const SizedBox(height: 6),
                        Row(children: [
                          Icon(Icons.account_balance_rounded, size: 16, color: pri),
                          const SizedBox(width: 6),
                          TextWidget(text: 'Bank Account Details', fontsize: bodySmall, fontWeight: bold, color: pri),
                        ]),
                        const SizedBox(height: 8),
                        _infoTile(Icons.account_balance_outlined, 'Bank Name', c.bankName ?? '—'),
                        _infoTile(Icons.pin_outlined, 'Account Number', c.bankAccountNo ?? '—'),
                        _infoTile(Icons.tag_rounded, 'IFSC Code', c.bankIfsc ?? '—'),
                        _infoTile(Icons.location_city_outlined, 'Branch', c.bankBranch ?? '—'),
                        _infoTile(Icons.account_box_outlined, 'Account Type', c.bankAccountType ?? '—'),
                        const SizedBox(height: 6),
                        const Divider(),
                      ],
                      _infoTile(Icons.calendar_today_outlined, 'Added On',
                          '${c.createdAt.day.toString().padLeft(2,'0')}/${c.createdAt.month.toString().padLeft(2,'0')}/${c.createdAt.year}'),
                      if (c.type.toLowerCase() != 'supplier') ...[
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _showCatalogDialog(context, c);
                          },
                          icon: const Icon(Icons.inventory_2_outlined, size: 16),
                          label: const Text('Manage Product Catalog & Specs'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Action buttons
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                Navigator.pop(context);
                                await _deleteCustomer(c.customerId);
                              },
                              icon: Icon(Icons.delete_outline_rounded, color: error, size: 16),
                              label: Text('Delete', style: TextStyle(color: error, fontSize: bodySmall, fontWeight: semiBold)),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: error.withOpacity(0.4)),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _showEditDialog(context, c);
                              },
                              icon: Icon(Icons.edit_outlined, color: pri, size: 16),
                              label: Text('Edit', style: TextStyle(color: pri, fontSize: bodySmall, fontWeight: semiBold)),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: pri.withOpacity(0.4)),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.check_rounded, size: 16),
                              label: const Text('Close'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pri,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: lightBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: pri, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(text: label, fontsize: 10, fontWeight: medium, color: secText),
                const SizedBox(height: 2),
                TextWidget(text: value, fontsize: bodySmall, fontWeight: semiBold, color: priText),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    return parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : name.length >= 2 ? name.substring(0, 2).toUpperCase() : name.toUpperCase();
  }

  Future<void> _deleteCustomer(String id) async {
    await CustomerService.deleteCustomer(id);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(children: [
            Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
            SizedBox(width: 8),
            Text('Party deleted successfully'),
          ]),
          backgroundColor: success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _showEditDialog(BuildContext context, CustomerModel c) {
    final nameCtrl            = TextEditingController(text: c.name);
    final gstCtrl             = TextEditingController(text: c.gstNumber ?? '');
    final panCtrl             = TextEditingController(text: c.panNumber ?? '');
    final contactCtrl         = TextEditingController(text: c.contactPerson ?? '');
    final mobileCtrl          = TextEditingController(text: c.mobile);
    final emailCtrl           = TextEditingController(text: c.email ?? '');
    final addressCtrl         = TextEditingController(text: c.address ?? '');
    final bankNameCtrl        = TextEditingController(text: c.bankName ?? '');
    final bankAccountNoCtrl   = TextEditingController(text: c.bankAccountNo ?? '');
    final bankIfscCtrl        = TextEditingController(text: c.bankIfsc ?? '');
    final bankBranchCtrl      = TextEditingController(text: c.bankBranch ?? '');
    final bankAccountTypeCtrl = TextEditingController(text: c.bankAccountType ?? 'Current');
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    bool fetchingGst = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 880),
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 10))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                  decoration: BoxDecoration(
                    color: pri,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.edit_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 10),
                      TextWidget(text: 'Edit Party', fontsize: bodyLarge, fontWeight: bold, color: Colors.white),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
                // Form
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // GST + Party / Company Name (Single Row)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: _editField('GST Number', gstCtrl, icon: Icons.receipt_long_rounded),
                                    ),
                                    const SizedBox(width: 6),
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: SizedBox(
                                        height: 48,
                                        child: ElevatedButton.icon(
                                          onPressed: fetchingGst ? null : () async {
                                            final rawInput = gstCtrl.text.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
                                            if (rawInput.length < 10) return;
                                            setLocalState(() => fetchingGst = true);
                                            try {
                                              final details = await GstService.fetchGstDetails(rawInput);
                                              if (details.gstin.isNotEmpty) gstCtrl.text = details.gstin;
                                              if (details.companyName.isNotEmpty) nameCtrl.text = details.companyName;
                                              if (details.panNumber.isNotEmpty) panCtrl.text = details.panNumber;
                                              if (details.address != null && details.address!.isNotEmpty) addressCtrl.text = details.address!;
                                            } catch (_) {
                                              if (rawInput.length >= 10 && panCtrl.text.isEmpty) {
                                                panCtrl.text = rawInput.length >= 12 ? rawInput.substring(2, 12) : rawInput.substring(0, 10);
                                              }
                                            } finally {
                                              setLocalState(() => fetchingGst = false);
                                            }
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: pri,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                          icon: fetchingGst
                                              ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                              : const Icon(Icons.bolt_rounded, size: 15),
                                          label: const Text('Get', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 6,
                                child: _editField('Party / Company Name', nameCtrl, required: true, icon: Icons.business_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Contact Person + PAN Number + Mobile Number (Single Row)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _editField('Contact Person', contactCtrl, icon: Icons.person_rounded),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _editField('PAN Number', panCtrl, icon: Icons.credit_card_rounded),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _editField('Mobile Number', mobileCtrl, required: true, icon: Icons.phone_rounded, keyboard: TextInputType.phone),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _editField('Email Address', emailCtrl, icon: Icons.email_rounded, keyboard: TextInputType.emailAddress),
                          const SizedBox(height: 14),
                          _editField('Address', addressCtrl, icon: Icons.location_on_rounded, maxLines: 2),
                          const SizedBox(height: 16),

                          // Bank Details Section
                          const Divider(),
                          const SizedBox(height: 8),
                          Row(children: [
                            Icon(Icons.account_balance_rounded, size: 16, color: pri),
                            const SizedBox(width: 6),
                            TextWidget(text: 'Bank Account Details', fontsize: bodySmall, fontWeight: bold, color: pri),
                          ]),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _editField('Bank Name', bankNameCtrl, icon: Icons.account_balance_outlined),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _editField('Account Number', bankAccountNoCtrl, icon: Icons.pin_outlined, keyboard: TextInputType.number),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _editField('IFSC Code', bankIfscCtrl, icon: Icons.tag_rounded),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _editField('Branch', bankBranchCtrl, icon: Icons.location_city_outlined),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _editField('Account Type', bankAccountTypeCtrl, icon: Icons.account_box_outlined),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Save button
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: saving ? null : () async {
                                if (!formKey.currentState!.validate()) return;
                                setLocalState(() => saving = true);
                                try {
                                  final updated = c.copyWith(
                                    name: nameCtrl.text.trim(),
                                    gstNumber: gstCtrl.text.trim().isEmpty ? null : gstCtrl.text.trim().toUpperCase(),
                                    panNumber: panCtrl.text.trim().isEmpty ? null : panCtrl.text.trim().toUpperCase(),
                                    contactPerson: contactCtrl.text.trim().isEmpty ? null : contactCtrl.text.trim(),
                                    mobile: mobileCtrl.text.trim(),
                                    email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                                    address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                                    bankName: bankNameCtrl.text.trim().isEmpty ? null : bankNameCtrl.text.trim(),
                                    bankAccountNo: bankAccountNoCtrl.text.trim().isEmpty ? null : bankAccountNoCtrl.text.trim(),
                                    bankIfsc: bankIfscCtrl.text.trim().isEmpty ? null : bankIfscCtrl.text.trim().toUpperCase(),
                                    bankBranch: bankBranchCtrl.text.trim().isEmpty ? null : bankBranchCtrl.text.trim(),
                                    bankAccountType: bankAccountTypeCtrl.text.trim().isEmpty ? null : bankAccountTypeCtrl.text.trim(),
                                  );
                                  await CustomerService.updateCustomer(updated);
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }
                                  await _load();
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                      content: const Row(children: [
                                        Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
                                        SizedBox(width: 8),
                                        Text('Party updated successfully'),
                                      ]),
                                      backgroundColor: success,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ));
                                  }
                                } catch (e) {
                                  setLocalState(() => saving = false);
                                }
                              },
                              icon: saving
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                saving ? 'Saving...' : 'Save Changes',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: bodyMedium),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pri,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _editField(String label, TextEditingController ctrl, {
    bool required = false,
    IconData? icon,
    TextInputType? keyboard,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: ctrl,
      keyboardType: keyboard,
      maxLines: maxLines,
      validator: required ? (v) => (v == null || v.isEmpty) ? 'Required' : null : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon != null ? Icon(icon, color: pri, size: 18) : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: pri, width: 2),
        ),
        labelStyle: TextStyle(color: secText, fontSize: bodySmall),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Parties',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 1,
      hideBackButton: true,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header row ──────────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: TextWidget(
                    text: '${_filtered.length} part${_filtered.length == 1 ? 'y' : 'ies'} found',
                    fontsize: bodySmall, fontWeight: normal, color: secText,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    await Navigator.pushNamed(context, '/customers/add');
                    // Reload list immediately after returning
                    await _load();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Party', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Search bar ───────────────────────────────────────────────
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
                boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6)],
              ),
              child: TextField(
                controller: _searchCtrl,
                style: TextStyle(fontSize: bodyMedium, color: priText),
                decoration: InputDecoration(
                  hintText: 'Search by name, mobile, GST...',
                  hintStyle: TextStyle(fontSize: bodySmall, color: hintColor),
                  prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close, color: secText, size: 18),
                          onPressed: () { _searchCtrl.clear(); },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // ── Filter Chips ─────────────────────────────────────────────
            Row(
              children: [
                _buildFilterChip('All'),
                const SizedBox(width: 8),
                _buildFilterChip('Customer'),
                const SizedBox(width: 8),
                _buildFilterChip('Supplier'),
              ],
            ),
            const SizedBox(height: 16),

            // ── Customer list ─────────────────────────────────────────────
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: pri.withOpacity(0.06),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.people_outline_rounded, size: 48, color: pri),
                              ),
                              const SizedBox(height: 16),
                              TextWidget(text: 'No parties found', fontsize: bodyLarge, fontWeight: semiBold, color: secText),
                              const SizedBox(height: 4),
                              TextWidget(text: 'Add your first party to get started.', fontsize: bodySmall, fontWeight: normal, color: hintColor),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: _filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, i) => _buildCustomerCard(_filtered[i]),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerCard(CustomerModel c) {
    final colors = [pri, accentBlue, accentAmber, success, alt];
    final colorIndex = c.customerId.codeUnits.fold(0, (a, b) => a + b) % colors.length;
    final avatarColor = colors[colorIndex];

    return GestureDetector(
      onTap: () => _showDetail(context, c),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor.withOpacity(0.6)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            // Avatar circle
            Container(
              width: 50, height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [avatarColor, avatarColor.withOpacity(0.6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: TextWidget(text: _initials(c.name), fontsize: bodySmall, fontWeight: bold, color: Colors.white),
            ),
            const SizedBox(width: 14),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TextWidget(text: c.name, fontsize: bodyMedium, fontWeight: bold, color: priText),
                      const SizedBox(width: 8),
                      // Party Type Badge (Customer / Supplier)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.type.toLowerCase() == 'supplier' 
                              ? Colors.purple.withOpacity(0.1) 
                              : Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: c.type.toLowerCase() == 'supplier' 
                                ? Colors.purple.withOpacity(0.3) 
                                : Colors.blue.withOpacity(0.3),
                          ),
                        ),
                        child: TextWidget(
                          text: c.type.isNotEmpty ? c.type : 'Customer',
                          fontsize: 10,
                          fontWeight: bold,
                          color: c.type.toLowerCase() == 'supplier' 
                              ? Colors.purple.shade700 
                              : Colors.blue.shade700,
                        ),
                      ),
                      if (c.customerId.startsWith('CUST-') || c.customerId.startsWith('SUPP-')) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: TextWidget(text: c.customerId, fontsize: 9, fontWeight: semiBold, color: secText),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (c.mobile.isNotEmpty) ...[
                        Icon(Icons.phone_rounded, size: 12, color: secText),
                        const SizedBox(width: 4),
                        TextWidget(text: c.mobile, fontsize: bodySmall, fontWeight: normal, color: secText),
                      ],
                      if (c.email != null && c.email!.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Icon(Icons.email_outlined, size: 12, color: secText),
                        const SizedBox(width: 4),
                        Flexible(child: TextWidget(text: c.email!, fontsize: bodySmall, fontWeight: normal, color: secText, oflow: TextOverflow.ellipsis)),
                      ],
                    ],
                  ),
                  if ((c.gstNumber != null && c.gstNumber!.isNotEmpty) || (c.contactPerson != null && c.contactPerson!.isNotEmpty)) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (c.gstNumber != null && c.gstNumber!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: TextWidget(text: 'GST: ${c.gstNumber!}', fontsize: 10, fontWeight: medium, color: pri),
                          ),
                        if (c.contactPerson != null && c.contactPerson!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: TextWidget(text: 'Contact: ${c.contactPerson!}', fontsize: 10, fontWeight: medium, color: Colors.amber.shade900),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Chevron
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: lightBg,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.chevron_right_rounded, color: secText, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  void _showCatalogDialog(BuildContext context, CustomerModel customer) {
    // Copy the customer's products list locally to work with
    List<CustomerProductModel> localProducts = List.from(customer.products);
    CustomerProductModel? selectedProduct;
    if (localProducts.isNotEmpty) {
      selectedProduct = localProducts.first;
    }
    
    // Form controllers for adding product / component
    final newProductCtrl = TextEditingController();
    final newCompNameCtrl = TextEditingController();
    
    List<String> newCompPhotos = [];
    CustomerComponentModel? editingComponent;
    
    List<Map<String, String>> newCompDocs = [];
    
    bool uploadingPhoto = false;
    bool uploadingDoc = false;
    bool savingCatalog = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                width: MediaQuery.of(ctx).size.width * 0.9,
                height: MediaQuery.of(ctx).size.height * 0.9,
                constraints: const BoxConstraints(maxWidth: 900, maxHeight: 650),
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 20)],
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      decoration: BoxDecoration(
                        color: pri,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.inventory_2_rounded, color: Colors.white, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextWidget(
                              text: 'Product Spec Catalog — ${customer.name}',
                              fontsize: titleMedium,
                              fontWeight: bold,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                          )
                        ],
                      ),
                    ),
                    
                    // Main Split Pane
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isNarrow = constraints.maxWidth < 600;
                          return Flex(
                            direction: isNarrow ? Axis.vertical : Axis.horizontal,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Left Panel: Product List
                              Container(
                                width: isNarrow ? null : 250,
                                height: isNarrow ? 200 : null,
                                decoration: BoxDecoration(
                                  border: isNarrow
                                      ? Border(bottom: BorderSide(color: borderColor))
                                      : Border(right: BorderSide(color: borderColor)),
                                  color: lightBg.withOpacity(0.3),
                                ),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: 'PRODUCTS', fontsize: 11, fontWeight: bold, color: secText),
                                const SizedBox(height: 12),
                                Expanded(
                                  child: localProducts.isEmpty
                                      ? Center(
                                          child: TextWidget(
                                            text: 'No products yet',
                                            fontsize: bodySmall,
                                            color: hintColor,
                                          ),
                                        )
                                      : ListView.builder(
                                          itemCount: localProducts.length,
                                          itemBuilder: (_, idx) {
                                            final prod = localProducts[idx];
                                            final isSel = selectedProduct?.name.toLowerCase() == prod.name.toLowerCase();
                                            return Container(
                                              margin: const EdgeInsets.only(bottom: 6),
                                              decoration: BoxDecoration(
                                                color: isSel ? pri.withOpacity(0.08) : Colors.transparent,
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: isSel ? pri.withOpacity(0.3) : Colors.transparent),
                                              ),
                                              child: ListTile(
                                                dense: true,
                                                title: TextWidget(
                                                  text: prod.name,
                                                  fontsize: bodySmall,
                                                  fontWeight: isSel ? bold : normal,
                                                  color: isSel ? pri : priText,
                                                ),
                                                trailing: IconButton(
                                                  icon: Icon(Icons.delete_outline_rounded, size: 16, color: error),
                                                  onPressed: () {
                                                    setDlgState(() {
                                                      localProducts.removeAt(idx);
                                                      if (selectedProduct?.name.toLowerCase() == prod.name.toLowerCase()) {
                                                        selectedProduct = localProducts.isNotEmpty ? localProducts.first : null;
                                                      }
                                                    });
                                                  },
                                                ),
                                                onTap: () {
                                                  setDlgState(() {
                                                    selectedProduct = prod;
                                                    // Clear new component forms when switching products
                                                    newCompNameCtrl.clear();
                                                    newCompPhotos = [];
                                                    newCompDocs.clear();
                                                    editingComponent = null;
                                                  });
                                                },
                                              ),
                                            );
                                          },
                                        ),
                                ),
                                const Divider(),
                                const SizedBox(height: 8),
                                // Add Product field
                                Row(
                                  children: [
                                    Expanded(
                                      child: InputTextField(
                                        controller: newProductCtrl,
                                        hintText: 'New Product Name',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: Icon(Icons.add_circle_outline_rounded, color: pri, size: 24),
                                      onPressed: () {
                                        final nm = newProductCtrl.text.trim();
                                        if (nm.isEmpty) return;
                                        if (localProducts.any((p) => p.name.toLowerCase() == nm.toLowerCase())) {
                                          return;
                                        }
                                        setDlgState(() {
                                          final newProd = CustomerProductModel(name: nm, components: []);
                                          localProducts.add(newProd);
                                          selectedProduct = newProd;
                                          newProductCtrl.clear();
                                        });
                                      },
                                    )
                                  ],
                                )
                              ],
                            ),
                          ),
                          
                          // Right Panel: Components Specs Management
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: selectedProduct == null
                                  ? Center(
                                      child: TextWidget(
                                        text: 'Add or select a product to manage manufactured components.',
                                        fontsize: bodyMedium,
                                        color: secText,
                                      ),
                                    )
                                  : Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            TextWidget(
                                              text: 'Components for: ${selectedProduct!.name}',
                                              fontsize: bodyLarge,
                                              fontWeight: bold,
                                              color: priText,
                                            ),
                                            TextWidget(
                                              text: '${selectedProduct!.components.length} components registered',
                                              fontsize: bodySmall,
                                              color: secText,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        
                                        // Component specification form expansion
                                        _buildAddComponentSection(
                                          setDlgState: setDlgState,
                                          selectedProduct: selectedProduct!,
                                          nameCtrl: newCompNameCtrl,
                                          photos: newCompPhotos,
                                          editingComponent: editingComponent,
                                          onPhotoUploadStart: () => setDlgState(() => uploadingPhoto = true),
                                          onPhotoUploadEnd: (url) {
                                            setDlgState(() {
                                              uploadingPhoto = false;
                                              newCompPhotos.add(url);
                                            });
                                          },
                                          onPhotoUploadError: () => setDlgState(() => uploadingPhoto = false),
                                          uploadingPhoto: uploadingPhoto,
                                          docs: newCompDocs,
                                          onDocUploadStart: () => setDlgState(() => uploadingDoc = true),
                                          onDocUploadEnd: (doc) {
                                            setDlgState(() {
                                              uploadingDoc = false;
                                              newCompDocs.add(doc);
                                            });
                                          },
                                          onDocUploadError: () => setDlgState(() => uploadingDoc = false),
                                          uploadingDoc: uploadingDoc,
                                          onSaveComponent: () {
                                            final compName = newCompNameCtrl.text.trim();
                                            if (compName.isEmpty || newCompPhotos.isEmpty) return;
                                            
                                            final updatedComps = List<CustomerComponentModel>.from(selectedProduct!.components);
                                            final mappedDocs = newCompDocs.map((d) => CustomerDocumentModel(name: d['name']!, url: d['url']!)).toList();
                                            
                                            if (editingComponent != null) {
                                              final idx = updatedComps.indexWhere((c) => c.name.toLowerCase() == editingComponent!.name.toLowerCase());
                                              if (idx != -1) {
                                                updatedComps[idx] = CustomerComponentModel(
                                                  name: compName,
                                                  photos: newCompPhotos,
                                                  photo: newCompPhotos.isNotEmpty ? newCompPhotos.first : '',
                                                  documents: mappedDocs,
                                                );
                                              }
                                            } else {
                                              if (updatedComps.any((c) => c.name.toLowerCase() == compName.toLowerCase())) return;
                                              updatedComps.add(CustomerComponentModel(
                                                name: compName,
                                                photos: newCompPhotos,
                                                photo: newCompPhotos.isNotEmpty ? newCompPhotos.first : '',
                                                documents: mappedDocs,
                                              ));
                                            }
                                            
                                            final updatedProd = CustomerProductModel(
                                              name: selectedProduct!.name,
                                              components: updatedComps,
                                            );
                                            
                                            setDlgState(() {
                                              final idx = localProducts.indexWhere((p) => p.name.toLowerCase() == selectedProduct!.name.toLowerCase());
                                              localProducts[idx] = updatedProd;
                                              selectedProduct = updatedProd;
                                              
                                              // Reset form
                                              newCompNameCtrl.clear();
                                              newCompPhotos = [];
                                              newCompDocs = [];
                                              editingComponent = null;
                                            });
                                          },
                                          onCancelEdit: () {
                                            setDlgState(() {
                                              newCompNameCtrl.clear();
                                              newCompPhotos = [];
                                              newCompDocs = [];
                                              editingComponent = null;
                                            });
                                          },
                                        ),
                                        
                                        const SizedBox(height: 16),
                                        // Component List Table
                                        Expanded(
                                          child: selectedProduct!.components.isEmpty
                                              ? Center(
                                                  child: TextWidget(
                                                    text: 'No components defined for this product yet. Add one above!',
                                                    fontsize: bodySmall,
                                                    color: hintColor,
                                                  ),
                                                )
                                              : ListView.builder(
                                                  itemCount: selectedProduct!.components.length,
                                                  itemBuilder: (_, cIdx) {
                                                    final comp = selectedProduct!.components[cIdx];
                                                    return Container(
                                                      margin: const EdgeInsets.only(bottom: 8),
                                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                      decoration: BoxDecoration(
                                                        color: lightBg.withOpacity(0.4),
                                                        borderRadius: BorderRadius.circular(10),
                                                        border: Border.all(color: borderColor),
                                                      ),
                                                      child: Row(
                                                        children: [
                                                          Builder(
                                                            builder: (context) {
                                                              final listToShow = comp.photos.isNotEmpty 
                                                                  ? comp.photos 
                                                                  : (comp.photo.isNotEmpty ? [comp.photo] : const <String>[]);
                                                              if (listToShow.isEmpty) {
                                                                return Container(
                                                                  width: 48,
                                                                  height: 48,
                                                                  decoration: BoxDecoration(
                                                                    color: Colors.grey.shade200,
                                                                    borderRadius: BorderRadius.circular(6),
                                                                  ),
                                                                  child: const Icon(Icons.broken_image_rounded, size: 18),
                                                                );
                                                              }
                                                              return Row(
                                                                mainAxisSize: MainAxisSize.min,
                                                                children: listToShow.take(3).map((ph) {
                                                                  return Container(
                                                                    margin: const EdgeInsets.only(right: 4),
                                                                    child: ClipRRect(
                                                                      borderRadius: BorderRadius.circular(6),
                                                                      child: Image.network(
                                                                        ph.startsWith('http') ? ph : ApiService.formatFileUrl(ph),
                                                                        width: 40,
                                                                        height: 40,
                                                                        fit: BoxFit.cover,
                                                                        errorBuilder: (_, __, ___) => Container(
                                                                          width: 40,
                                                                          height: 40,
                                                                          color: Colors.grey.shade300,
                                                                          child: const Icon(Icons.broken_image_rounded, size: 14),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  );
                                                                }).toList(),
                                                              );
                                                            },
                                                          ),
                                                          const SizedBox(width: 12),
                                                          // Component details
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                              children: [
                                                                TextWidget(text: comp.name, fontsize: bodySmall, fontWeight: bold, color: priText),
                                                                const SizedBox(height: 2),
                                                                TextWidget(
                                                                  text: '${comp.documents.length} drawings / spec documents attached',
                                                                  fontsize: 10,
                                                                  color: secText,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          // Document spec list
                                                          if (comp.documents.isNotEmpty)
                                                            Wrap(
                                                              spacing: 6,
                                                              children: comp.documents.map((d) {
                                                                return Tooltip(
                                                                  message: 'View ${d.name}',
                                                                  child: InkWell(
                                                                    onTap: () => html.window.open(d.url!.startsWith('http') ? d.url! : ApiService.serverBaseUrl + '${d.url}', '_blank'),
                                                                    child: Container(
                                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                                      decoration: BoxDecoration(
                                                                        color: Colors.blue.withOpacity(0.08),
                                                                        borderRadius: BorderRadius.circular(6),
                                                                        border: Border.all(color: Colors.blue.withOpacity(0.2)),
                                                                      ),
                                                                      child: Row(
                                                                        mainAxisSize: MainAxisSize.min,
                                                                        children: [
                                                                          const Icon(Icons.picture_as_pdf_rounded, size: 12, color: Colors.blue),
                                                                          const SizedBox(width: 4),
                                                                          TextWidget(text: d.name.length > 10 ? '${d.name.substring(0, 8)}..' : d.name, fontsize: 9, color: Colors.blue),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                  ),
                                                                );
                                                              }).toList(),
                                                            ),
                                                          const SizedBox(width: 12),
                                                          // Edit button
                                                          IconButton(
                                                            icon: const Icon(Icons.edit_outlined, color: Colors.amber, size: 18),
                                                            onPressed: () {
                                                              setDlgState(() {
                                                                editingComponent = comp;
                                                                newCompNameCtrl.text = comp.name;
                                                                newCompPhotos = List<String>.from(comp.photos.isNotEmpty ? comp.photos : [comp.photo]);
                                                                newCompDocs = comp.documents.map((d) => {'name': d.name, 'url': d.url}).toList();
                                                              });
                                                            },
                                                          ),
                                                          IconButton(
                                                            icon: Icon(Icons.delete_outline_rounded, color: error, size: 18),
                                                            onPressed: () {
                                                              setDlgState(() {
                                                                final updated = List<CustomerComponentModel>.from(selectedProduct!.components);
                                                                updated.removeAt(cIdx);
                                                                
                                                                final updatedProd = CustomerProductModel(
                                                                  name: selectedProduct!.name,
                                                                  components: updated,
                                                                );
                                                                final idx = localProducts.indexWhere((p) => p.name.toLowerCase() == selectedProduct!.name.toLowerCase());
                                                                localProducts[idx] = updatedProd;
                                                                selectedProduct = updatedProd;
                                                                if (editingComponent?.name.toLowerCase() == comp.name.toLowerCase()) {
                                                                  editingComponent = null;
                                                                  newCompNameCtrl.clear();
                                                                  newCompPhotos = [];
                                                                  newCompDocs = [];
                                                                }
                                                              });
                                                            },
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  },
                                                ),
                                        )
                                      ],
                                    ),
                            ),
                          ),
                            ],
                          );
                        }
                      ),
                    ),
                    
                    // Footer action buttons
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: borderColor)),
                        color: lightBg.withOpacity(0.2),
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _load(); // Reload main customer list view
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: TextWidget(text: 'Close', fontsize: bodySmall, color: secText),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: savingCatalog ? null : () async {
                              setDlgState(() => savingCatalog = true);
                              try {
                                final updatedCustomer = customer.copyWith(products: localProducts);
                                await CustomerService.updateCustomer(updatedCustomer);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: const Text('Customer catalog updated successfully!'),
                                      backgroundColor: success,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  Navigator.pop(ctx);
                                  _load(); // Reload main view list
                                }
                              } catch (e) {
                                setDlgState(() => savingCatalog = false);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text('Error: ${e.toString()}'),
                                      backgroundColor: error,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              }
                            },
                            icon: savingCatalog
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.save_rounded, size: 16),
                            label: TextWidget(
                              text: savingCatalog ? 'Saving Catalog...' : 'Save Catalog Details',
                              fontsize: bodySmall,
                              fontWeight: bold,
                              color: Colors.white,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: pri,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          )
                        ],
                      ),
                    )
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAddComponentSection({
    required StateSetter setDlgState,
    required CustomerProductModel selectedProduct,
    required TextEditingController nameCtrl,
    required List<String> photos,
    required CustomerComponentModel? editingComponent,
    required VoidCallback onPhotoUploadStart,
    required Function(String url) onPhotoUploadEnd,
    required VoidCallback onPhotoUploadError,
    required bool uploadingPhoto,
    required List<Map<String, String>> docs,
    required VoidCallback onDocUploadStart,
    required Function(Map<String, String> doc) onDocUploadEnd,
    required VoidCallback onDocUploadError,
    required bool uploadingDoc,
    required VoidCallback onSaveComponent,
    required VoidCallback onCancelEdit,
  }) {
    final isEdit = editingComponent != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isEdit ? Colors.amber.withOpacity(0.03) : pri.withOpacity(0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isEdit ? Colors.amber.withOpacity(0.2) : pri.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(
                text: isEdit ? 'EDIT COMPONENT SPECIFICATION' : 'ADD NEW COMPONENT SPECIFICATION', 
                fontsize: 9, 
                fontWeight: bold, 
                color: isEdit ? Colors.amber.shade800 : pri
              ),
              if (isEdit)
                TextButton(
                  onPressed: onCancelEdit,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: const TextWidget(text: 'Cancel Edit', fontsize: 9, color: Colors.red, fontWeight: FontWeight.bold),
                )
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InputTextField(
                      controller: nameCtrl,
                      hintText: 'Component Name (e.g. Trigger Bar, Barrel)',
                      enabled: !isEdit, // Name shouldn't be edited once created to prevent DB key mismatch
                    ),
                    const SizedBox(height: 10),
                    
                    // Photos upload row
                    const TextWidget(text: 'Photos (Multiple, at least one photo is required *)', fontsize: 9, fontWeight: FontWeight.bold),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (photos.isNotEmpty)
                          Container(
                            height: 50,
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              shrinkWrap: true,
                              itemCount: photos.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final url = photos[idx];
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: Image.network(
                                        url.startsWith('http') ? url : ApiService.formatFileUrl(url),
                                        width: 50,
                                        height: 50,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 50,
                                          height: 50,
                                          color: Colors.grey.shade200,
                                          child: const Icon(Icons.broken_image, size: 14),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: -3,
                                      right: -3,
                                      child: GestureDetector(
                                        onTap: () {
                                          setDlgState(() {
                                            photos.removeAt(idx);
                                          });
                                        },
                                        child: Container(
                                          decoration: const BoxDecoration(
                                            color: Colors.red,
                                            shape: BoxShape.circle,
                                          ),
                                          padding: const EdgeInsets.all(2),
                                          child: const Icon(Icons.close, size: 8, color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        if (photos.isNotEmpty) const SizedBox(width: 12),
                        GestureDetector(
                          onTap: uploadingPhoto ? null : () async {
                            final picked = await pickFileBytes();
                            if (picked == null) return;
                            onPhotoUploadStart();
                            try {
                              final res = await ApiService.uploadFile(
                                '/upload-basic',
                                picked['name']!,
                                picked['bytes'] as List<int>,
                              );
                              if (res != null && res['url'] != null) {
                                onPhotoUploadEnd(res['url'].toString());
                              } else {
                                onPhotoUploadError();
                              }
                            } catch (_) {
                              onPhotoUploadError();
                            }
                          },
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: photos.isEmpty ? Colors.red : borderColor),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            alignment: Alignment.center,
                            child: uploadingPhoto
                                ? const CircularProgressIndicator(strokeWidth: 1.5)
                                : const Icon(Icons.add_a_photo_outlined, size: 16, color: Colors.blue),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      onPressed: uploadingDoc ? null : () async {
                        final picked = await pickFileBytes();
                        if (picked == null) return;
                        onDocUploadStart();
                        try {
                          final res = await ApiService.uploadFile(
                            '/upload-basic',
                            picked['name']!,
                            picked['bytes'] as List<int>,
                          );
                          if (res != null && res['url'] != null) {
                            onDocUploadEnd({
                              'name': picked['name']!,
                              'url': res['url'].toString()
                            });
                          } else {
                            onDocUploadError();
                          }
                        } catch (_) {
                          onDocUploadError();
                        }
                      },
                      icon: uploadingDoc
                          ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.blue))
                          : const Icon(Icons.picture_as_pdf_outlined, size: 14),
                      label: TextWidget(text: uploadingDoc ? 'Uploading...' : 'Add Drawing/Doc', fontsize: bodySmall),
                    ),
                    const SizedBox(height: 8),
                    // Attached docs display inside uploader area
                    if (docs.isNotEmpty)
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: borderColor),
                        ),
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          itemCount: docs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 4),
                          itemBuilder: (context, dIdx) {
                            final doc = docs[dIdx];
                            final name = doc['name'] ?? 'Drawing';
                            return Row(
                              children: [
                                const Icon(Icons.picture_as_pdf, size: 10, color: Colors.blue),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: TextWidget(
                                    text: name,
                                    fontsize: 8,
                                    maxline: 1,
                                    oflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    setDlgState(() {
                                      docs.removeAt(dIdx);
                                    });
                                  },
                                  child: const Icon(Icons.cancel, size: 12, color: Colors.red),
                                ),
                              ],
                            );
                          },
                        ),
                      )
                    else
                      Container(
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: borderColor),
                        ),
                        child: const TextWidget(text: 'No drawings attached', fontsize: 9, color: hintColor),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: (nameCtrl.text.trim().isEmpty || photos.isEmpty) ? null : onSaveComponent,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isEdit ? Colors.amber.shade700 : pri,
                  minimumSize: const Size(90, 115),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: TextWidget(
                  text: isEdit ? 'Save\nChanges' : 'Add\nSpec', 
                  fontsize: bodySmall, 
                  fontWeight: bold, 
                  color: Colors.white,
                  textAlign: TextAlign.center,
                ),
              )
            ],
          ),
        ],
      ),
    );
  }
}
