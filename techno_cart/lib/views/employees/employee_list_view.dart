import 'package:flutter/material.dart';
import 'package:techno_cart/models/employee_model.dart';
import 'package:techno_cart/services/employee_service.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';

class EmployeeListView extends StatefulWidget {
  const EmployeeListView({super.key});

  @override
  State<EmployeeListView> createState() => _EmployeeListViewState();
}

class _EmployeeListViewState extends State<EmployeeListView> {
  List<EmployeeModel> _all = [];
  List<EmployeeModel> _filtered = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();
  String _selectedRole = 'All';

  static const _roleFilters = ['All', 'manager', 'programmer', 'quality', 'operator'];

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await EmployeeService.getEmployees();
    if (mounted) {
      setState(() {
        _all = data;
        _loading = false;
      });
      _applyFilters();
    }
  }

  void _applyFilters() {
    final q = _searchCtrl.text.toLowerCase();
    final currentUsername = (ApiService.username ?? '').trim().toLowerCase();
    setState(() {
      _filtered = _all.where((e) {
        if (e.role == 'admin') return false;

        // Exclude the currently logged-in user from the directory list
        if (currentUsername.isNotEmpty && e.name.trim().toLowerCase() == currentUsername) {
          return false;
        }

        final matchSearch = q.isEmpty ||
            e.name.toLowerCase().contains(q) ||
            e.displayCode.toLowerCase().contains(q) ||
            e.mobile.contains(q);
        final matchRole = _selectedRole == 'All' || e.role.toLowerCase() == _selectedRole.toLowerCase();
        return matchSearch && matchRole;
      }).toList();
    });
  }

  Color _roleColor(String role) {
    switch (role.toLowerCase()) {
      case 'admin':
        return pri;
      case 'manager':
        return accentBlue;
      case 'programmer':
      case 'programer':
        return const Color(0xFF8B5CF6);
      case 'quality':
        return const Color(0xFF10B981);
      case 'operator':
        return accentAmber;
      default:
        return alt;
    }
  }

  String _roleFilterLabel(String role) {
    if (role == 'All') return 'All';
    switch (role.toLowerCase()) {
      case 'admin':
        return 'Admin';
      case 'manager':
        return 'Manager';
      case 'programmer':
      case 'programer':
        return 'Programmer';
      case 'quality':
        return 'Quality';
      case 'operator':
        return 'Operator';
      default:
        return 'Operator';
    }
  }

  void _showDetail(BuildContext context, EmployeeModel e) {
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
              // Header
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
                        text: _initials(e.name),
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
                          TextWidget(text: e.name, fontsize: bodyLarge, fontWeight: bold, color: Colors.white),
                          const SizedBox(height: 6),
                          _roleBadge(e.role, onDark: true),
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
              // Content details
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      _infoTile(Icons.badge_outlined, 'Employee ID', e.displayCode),
                      _infoTile(Icons.phone_outlined, 'Mobile Number', e.mobile.isEmpty ? '—' : e.mobile),
                      if (e.role.toLowerCase() == 'operator')
                        _infoTile(Icons.pin_rounded, 'Operator PIN Code', e.pin != null && e.pin!.isNotEmpty ? e.pin! : 'Not Set', textColor: Colors.amber.shade900)
                      else
                        _infoTile(Icons.email_outlined, 'Email Address', e.email ?? '—'),
                      _infoTile(Icons.work_outline_rounded, 'Role Department', e.roleLabel),
                      _infoTile(Icons.calendar_today_outlined, 'Joining Date',
                          '${e.joiningDate.day.toString().padLeft(2,'0')}/${e.joiningDate.month.toString().padLeft(2,'0')}/${e.joiningDate.year}'),
                      _infoTile(
                        Icons.info_outline_rounded,
                        'Status',
                        e.isActive ? 'Active Member' : 'Inactive / Suspended',
                        textColor: e.isActive ? success : error,
                      ),
                      const SizedBox(height: 16),
                      // Action Buttons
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
                                await _removeEmployee(e.employeeId);
                              },
                              icon: Icon(Icons.delete_outline_rounded, color: error, size: 16),
                              label: Text('Remove', style: TextStyle(color: error, fontSize: bodySmall, fontWeight: semiBold)),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: error.withOpacity(0.4)),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _showEditDialog(context, e);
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

  Widget _infoTile(IconData icon, String label, String value, {Color? textColor}) {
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
                TextWidget(text: value, fontsize: bodySmall, fontWeight: semiBold, color: textColor ?? priText),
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

  Future<void> _removeEmployee(String id) async {
    await EmployeeService.deleteEmployee(id);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(children: [
            Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
            SizedBox(width: 8),
            Text('Employee removed successfully'),
          ]),
          backgroundColor: success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _showEditDialog(BuildContext context, EmployeeModel e) {
    final nameCtrl = TextEditingController(text: e.name);
    final mobileCtrl = TextEditingController(text: e.mobile);
    final emailCtrl = TextEditingController(text: e.email ?? '');
    final codeCtrl = TextEditingController(text: e.displayCode);
    final pinCtrl = TextEditingController(text: e.pin ?? '');
    final passwordCtrl = TextEditingController();
    bool obscurePassword = true;
    bool obscurePin = true;
    String currentRole = e.role;
    bool activeStatus = e.isActive;
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 480),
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
                      TextWidget(text: 'Edit Employee Details', fontsize: bodyLarge, fontWeight: bold, color: Colors.white),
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
                // Scrollable Form
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Dropdown for Role
                          DropdownButtonFormField<String>(
                            value: (const ['manager', 'programmer', 'programer', 'quality', 'operator'].contains(currentRole.toLowerCase()))
                                ? (currentRole.toLowerCase() == 'programer' ? 'programmer' : currentRole.toLowerCase())
                                : 'operator',
                            items: const [
                              DropdownMenuItem(value: 'manager', child: Text('Manager')),
                              DropdownMenuItem(value: 'programmer', child: Text('Programmer')),
                              DropdownMenuItem(value: 'quality', child: Text('Quality')),
                              DropdownMenuItem(value: 'operator', child: Text('Operator')),
                            ],
                            onChanged: (v) => setLocalState(() => currentRole = v!),
                            decoration: InputDecoration(
                              labelText: 'Role',
                              prefixIcon: Icon(Icons.work_rounded, color: pri, size: 18),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _editField(
                            'Full Name',
                            nameCtrl,
                            required: true,
                            icon: Icons.person_rounded,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final val = v.trim().toLowerCase();
                              final dup = _all.cast<EmployeeModel?>().firstWhere(
                                (item) => item != null && item.employeeId != e.employeeId && item.name.trim().toLowerCase() == val,
                                orElse: () => null,
                              );
                              if (dup != null) return 'Name already exists';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _editField(
                            'Employee Code',
                            codeCtrl,
                            required: true,
                            icon: Icons.badge_rounded,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final val = v.trim().toLowerCase();
                              final dup = _all.cast<EmployeeModel?>().firstWhere(
                                (item) => item != null && item.employeeId != e.employeeId && item.employeeCode.trim().toLowerCase() == val,
                                orElse: () => null,
                              );
                              if (dup != null) return 'Code already assigned to ${dup.name}';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _editField('Mobile Number', mobileCtrl, required: true, icon: Icons.phone_rounded, keyboard: TextInputType.phone),
                          const SizedBox(height: 12),

                          if (currentRole.toLowerCase() == 'operator') ...[
                            _editField(
                              'Operator PIN Code',
                              pinCtrl,
                              required: true,
                              icon: Icons.pin_rounded,
                              keyboard: TextInputType.number,
                              obscure: obscurePin,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscurePin ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 18,
                                  color: secText,
                                ),
                                onPressed: () => setLocalState(() => obscurePin = !obscurePin),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Required for Operator';
                                if (v.trim().length < 4) return 'PIN must be at least 4 digits';
                                final pinVal = v.trim();
                                final dup = _all.cast<EmployeeModel?>().firstWhere(
                                  (item) => item != null &&
                                      item.employeeId != e.employeeId &&
                                      item.role.toLowerCase() == 'operator' &&
                                      (item.pin ?? '').trim() == pinVal,
                                  orElse: () => null,
                                );
                                if (dup != null) return 'PIN already assigned to ${dup.name}';
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                          ] else ...[
                            _editField('Email Address', emailCtrl, required: true, icon: Icons.email_rounded, keyboard: TextInputType.emailAddress),
                            const SizedBox(height: 12),
                            _editField(
                              'New Password (leave blank to keep current)',
                              passwordCtrl,
                              icon: Icons.lock_rounded,
                              obscure: obscurePassword,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 18,
                                  color: secText,
                                ),
                                onPressed: () => setLocalState(() => obscurePassword = !obscurePassword),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 16),
                          // Active status toggle switch
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(text: 'Active Status', fontsize: bodyMedium, fontWeight: semiBold, color: priText),
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => setLocalState(() => activeStatus = !activeStatus),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeInOut,
                                    width: 36,
                                    height: 20,
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(20),
                                      color: activeStatus ? success : const Color(0xffD1D5DB),
                                    ),
                                    child: AnimatedAlign(
                                      duration: const Duration(milliseconds: 200),
                                      curve: Curves.easeInOut,
                                      alignment: activeStatus ? Alignment.centerRight : Alignment.centerLeft,
                                      child: Container(
                                        width: 16,
                                        height: 16,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Color(0x1F000000),
                                              blurRadius: 2,
                                              offset: Offset(0, 1),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          // Submit action
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: saving ? null : () async {
                                if (!formKey.currentState!.validate()) return;
                                setLocalState(() => saving = true);
                                try {
                                  final updated = e.copyWith(
                                    name: nameCtrl.text.trim(),
                                    mobile: mobileCtrl.text.trim(),
                                    email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                                    employeeCode: codeCtrl.text.trim(),
                                    pin: pinCtrl.text.trim(),
                                    role: currentRole,
                                    isActive: activeStatus,
                                  );
                                  await EmployeeService.updateEmployee(
                                    updated,
                                    password: passwordCtrl.text.trim().isEmpty ? null : passwordCtrl.text.trim(),
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await _load();
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                      content: const Row(children: [
                                        Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
                                        SizedBox(width: 8),
                                        Text('Employee updated successfully'),
                                      ]),
                                      backgroundColor: success,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ));
                                  }
                                } catch (e) {
                                  setLocalState(() => saving = false);
                                  if (ctx.mounted) {
                                    final errText = e.toString().replaceAll(RegExp(r'^(Exception:\s*)+'), '').trim();
                                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                      content: Row(children: [
                                        const Icon(Icons.error_outline, color: Colors.white, size: 16),
                                        const SizedBox(width: 8),
                                        Expanded(child: Text(errText)),
                                      ]),
                                      backgroundColor: error,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ));
                                  }
                                }
                              },
                              icon: saving
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.save_rounded, size: 18),
                              label: Text(saving ? 'Saving...' : 'Save Changes', style: const TextStyle(fontWeight: FontWeight.w600)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pri,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
    bool obscure = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      keyboardType: keyboard,
      maxLines: maxLines,
      obscureText: obscure,
      validator: validator ?? (required ? (v) => (v == null || v.isEmpty) ? 'Required' : null : null),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon != null ? Icon(icon, color: pri, size: 18) : null,
        suffixIcon: suffixIcon,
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


  Widget _avatar(EmployeeModel e, {double size = 44}) {
    final color = _roleColor(e.role);
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color, color.withOpacity(0.65)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: TextWidget(text: _initials(e.name), fontsize: bodySmall, fontWeight: bold, color: Colors.white),
    );
  }

  Widget _roleBadge(String role, {bool onDark = false}) {
    final color = _roleColor(role);
    const labelMap = {
      'admin':      'Admin',
      'manager':    'Manager',
      'programmer': 'Programmer',
      'programer':  'Programmer',
      'quality':    'Quality',
      'operator':   'Operator',
    };
    final label = labelMap[role.toLowerCase()] ?? 'Operator';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withOpacity(0.18) : color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: TextWidget(
        text: label,
        fontsize: 10,
        fontWeight: bold,
        color: onDark ? Colors.white : color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Employees',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 2,
      hideBackButton: true,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(text: 'Employee Directory', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
                      TextWidget(
                        text: '${_filtered.length} employee${_filtered.length == 1 ? '' : 's'} found',
                        fontsize: bodySmall, fontWeight: normal, color: secText,
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    final refresh = await Navigator.pushNamed(context, '/employees/add');
                    if (refresh == true) {
                      await _load();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Employee', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search bar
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
                  hintText: 'Search by name, ID, department...',
                  hintStyle: TextStyle(fontSize: bodySmall, color: hintColor),
                  prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close, color: secText, size: 18),
                          onPressed: () => _searchCtrl.clear(),
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Role filter chips
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _roleFilters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final r = _roleFilters[i];
                  final selected = _selectedRole == r;
                  final color = r == 'All' ? pri : _roleColor(r);
                  return GestureDetector(
                    onTap: () {
                      setState(() => _selectedRole = r);
                      _applyFilters();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? color : priBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: selected ? color : borderColor),
                      ),
                      child: TextWidget(
                        text: _roleFilterLabel(r),
                        fontsize: bodySmall,
                        fontWeight: semiBold,
                        color: selected ? Colors.white : secText,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Employee list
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
                                child: Icon(Icons.badge_outlined, size: 48, color: pri),
                              ),
                              const SizedBox(height: 16),
                              TextWidget(text: 'No employees found', fontsize: bodyLarge, fontWeight: semiBold, color: secText),
                              const SizedBox(height: 4),
                              TextWidget(text: 'Add your first employee to get started.', fontsize: bodySmall, fontWeight: normal, color: hintColor),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: _filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, i) => _buildCard(_filtered[i]),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(EmployeeModel e) {
    final roleColor = _roleColor(e.role);
    return GestureDetector(
      onTap: () => _showDetail(context, e),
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
            _avatar(e, size: 50),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: TextWidget(
                                text: e.name,
                                fontsize: bodyMedium,
                                fontWeight: bold,
                                color: priText,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A2F59).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: TextWidget(
                                text: e.displayCode,
                                fontsize: 11,
                                fontWeight: bold,
                                color: const Color(0xFF0A2F59),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _roleBadge(e.role),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (e.mobile.isNotEmpty) ...[
                        Icon(Icons.phone_rounded, size: 13, color: secText),
                        const SizedBox(width: 4),
                        TextWidget(text: e.mobile, fontsize: bodySmall, fontWeight: normal, color: secText),
                      ],
                      if (e.email != null && e.email!.isNotEmpty && e.role.toLowerCase() != 'operator') ...[
                        const SizedBox(width: 12),
                        Icon(Icons.email_outlined, size: 13, color: secText),
                        const SizedBox(width: 4),
                        Flexible(
                          child: TextWidget(
                            text: e.email!,
                            fontsize: bodySmall,
                            fontWeight: normal,
                            color: secText,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 8, height: 8,
                        decoration: BoxDecoration(
                          color: e.isActive ? success : error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      TextWidget(
                        text: e.isActive ? 'Active' : 'Inactive',
                        fontsize: 11,
                        fontWeight: medium,
                        color: e.isActive ? success : error,
                      ),
                      if (e.role.toLowerCase() == 'operator') ...[
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.pin_rounded, size: 12, color: Colors.amber.shade900),
                              const SizedBox(width: 4),
                              TextWidget(
                                text: 'PIN: ${e.pin != null && e.pin!.isNotEmpty ? e.pin! : 'Not Set'}',
                                fontsize: 11,
                                fontWeight: bold,
                                color: Colors.amber.shade900,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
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
}
