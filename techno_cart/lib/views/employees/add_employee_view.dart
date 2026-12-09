import 'package:flutter/material.dart';
import 'package:techno_cart/models/employee_model.dart';
import 'package:techno_cart/services/employee_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class AddEmployeeView extends StatefulWidget {
  const AddEmployeeView({super.key});

  @override
  State<AddEmployeeView> createState() => _AddEmployeeViewState();
}

class _AddEmployeeViewState extends State<AddEmployeeView> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl     = TextEditingController();
  final _mobileCtrl   = TextEditingController();
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _codeCtrl     = TextEditingController(text: 'EMP${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}');
  final _pinCtrl      = TextEditingController();
  bool _obscurePassword = true;
  bool _obscurePin      = true;

  String? _selectedRole;
  DateTime? _joiningDate;
  bool _submitting = false;
  List<EmployeeModel> _existingEmployees = [];

  // Role display map
  static const _roleOptions = {
    'manager':    '👔 Manager',
    'programmer': '💻 Programmer',
    'quality':    '🔬 Quality',
    'operator':   '🔧 Operator',
  };

  @override
  void initState() {
    super.initState();
    _loadExistingEmployees();
  }

  Future<void> _loadExistingEmployees() async {
    try {
      final list = await EmployeeService.getEmployees();
      if (mounted) setState(() => _existingEmployees = list);
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickJoiningDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(primary: pri, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _joiningDate = picked);
  }

  Future<void> _submit() async {
    if (_selectedRole == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an Employee Role'), backgroundColor: Colors.orange),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_joiningDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a joining date'), backgroundColor: Colors.orange),
      );
      return;
    }
    setState(() => _submitting = true);

    try {
      final employee = EmployeeModel(
        employeeId: _codeCtrl.text.trim().isNotEmpty ? _codeCtrl.text.trim() : EmployeeService.generateId(),
        employeeCode: _codeCtrl.text.trim(),
        name: _nameCtrl.text.trim(),
        mobile: _mobileCtrl.text.trim(),
        email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        role: _selectedRole!,
        joiningDate: _joiningDate!,
        pin: _pinCtrl.text.trim(),
      );

      await EmployeeService.addEmployee(employee, _passwordCtrl.text.trim().isNotEmpty ? _passwordCtrl.text.trim() : (_pinCtrl.text.trim().isNotEmpty ? _pinCtrl.text.trim() : 'password123'));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
              const SizedBox(width: 8),
              Text('${employee.name} added successfully!'),
            ]),
            backgroundColor: success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        final errText = e.toString().replaceAll(RegExp(r'^(Exception:\s*)+'), '').trim();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(errText)),
              ],
            ),
            backgroundColor: error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Add Employee',
      userName: 'Admin',
      userRole: 'admin',
      selectedIndex: 3,
      onBack: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/employees');
        }
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── 1. Job Role & Information ──────────────────────────────────
              _sectionCard(
                icon: Icons.work_rounded,
                title: 'Job Role & Account Details',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildField(
                      label: 'Employee Role',
                      required: true,
                      child: _dropdown<String>(
                        value: _selectedRole,
                        hintText: 'Select Employee Role',
                        items: _roleOptions.entries
                            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                            .toList(),
                        onChanged: (v) {
                          setState(() => _selectedRole = v);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              if (_selectedRole != null) ...[
                const SizedBox(height: 20),

                // ── 2. Personal & Security Details ───────────────────────────────
                _sectionCard(
                  icon: Icons.person_rounded,
                  title: 'Personal & Security Details',
                  child: Column(
                    children: [
                      _buildField(
                        label: 'Full Name',
                        required: true,
                        child: InputTextField(
                          controller: _nameCtrl,
                          hintText: 'e.g. Ravi Kumar',
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Required';
                            final nameVal = v.trim().toLowerCase();
                            final dup = _existingEmployees.cast<EmployeeModel?>().firstWhere(
                              (e) => e != null && e.name.trim().toLowerCase() == nameVal,
                              orElse: () => null,
                            );
                            if (dup != null) {
                              return 'An employee with this name already exists';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (_selectedRole == 'operator') ...[
                        _fieldRow(
                          left: _buildField(
                            label: 'Mobile Number',
                            required: true,
                            child: InputTextField(
                              controller: _mobileCtrl,
                              hintText: 'e.g. 9876543210',
                              keyboardType: TextInputType.phone,
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Required';
                                if (v.length < 10) return 'Enter valid mobile number';
                                return null;
                              },
                            ),
                          ),
                          right: _buildField(
                            label: 'Employee Code',
                            required: true,
                            child: InputTextField(
                              controller: _codeCtrl,
                              hintText: 'e.g. OP01 / EMP01',
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Required';
                                final code = v.trim().toLowerCase();
                                final dup = _existingEmployees.cast<EmployeeModel?>().firstWhere(
                                  (e) => e != null && e.employeeCode.trim().toLowerCase() == code,
                                  orElse: () => null,
                                );
                                if (dup != null) {
                                  return 'Code already assigned to ${dup.name}';
                                }
                                return null;
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _fieldRow(
                          left: _buildField(
                            label: 'Operator PIN Code',
                            required: true,
                            child: InputTextField(
                              controller: _pinCtrl,
                              hintText: 'e.g. 1234',
                              keyboardType: TextInputType.number,
                              obscureText: _obscurePin,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePin ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 20,
                                  color: secText,
                                ),
                                onPressed: () {
                                  setState(() => _obscurePin = !_obscurePin);
                                },
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'PIN code required for operator';
                                }
                                if (v.trim().length < 4) {
                                  return 'PIN must be at least 4 digits';
                                }
                                final pinVal = v.trim();
                                final dup = _existingEmployees.cast<EmployeeModel?>().firstWhere(
                                  (e) => e != null && e.role.toLowerCase() == 'operator' && (e.pin ?? '').trim() == pinVal,
                                  orElse: () => null,
                                );
                                if (dup != null) {
                                  return 'PIN already assigned to ${dup.name}';
                                }
                                return null;
                              },
                            ),
                          ),
                          right: _buildField(
                            label: 'Joining Date',
                            required: true,
                            child: GestureDetector(
                              onTap: _pickJoiningDate,
                              child: Container(
                                width: double.infinity,
                                height: 48,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: priBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.calendar_today_rounded, color: secText, size: 18),
                                    const SizedBox(width: 10),
                                    TextWidget(
                                      text: _joiningDate == null
                                          ? 'Select joining date'
                                          : '${_joiningDate!.day.toString().padLeft(2, '0')}/${_joiningDate!.month.toString().padLeft(2, '0')}/${_joiningDate!.year}',
                                      fontsize: bodyMedium,
                                      fontWeight: normal,
                                      color: _joiningDate == null ? hintColor : priText,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        _fieldRow(
                          left: _buildField(
                            label: 'Mobile Number',
                            required: true,
                            child: InputTextField(
                              controller: _mobileCtrl,
                              hintText: 'e.g. 9876543210',
                              keyboardType: TextInputType.phone,
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Required';
                                if (v.length < 10) return 'Enter valid mobile number';
                                return null;
                              },
                            ),
                          ),
                          right: _buildField(
                            label: 'Email Address',
                            required: true,
                            child: InputTextField(
                              controller: _emailCtrl,
                              hintText: 'e.g. ravi@company.com',
                              keyboardType: TextInputType.emailAddress,
                              isValidatorEnable: true,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Required for ${_roleOptions[_selectedRole] ?? 'Staff'}';
                                }
                                final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                                if (!emailRegex.hasMatch(v.trim())) return 'Enter valid email';
                                return null;
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _fieldRow(
                          left: _buildField(
                            label: 'Employee Code',
                            required: true,
                            child: InputTextField(
                              controller: _codeCtrl,
                              hintText: 'e.g. EMP01',
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Required';
                                final code = v.trim().toLowerCase();
                                final dup = _existingEmployees.cast<EmployeeModel?>().firstWhere(
                                  (e) => e != null && e.employeeCode.trim().toLowerCase() == code,
                                  orElse: () => null,
                                );
                                if (dup != null) {
                                  return 'Code already assigned to ${dup.name}';
                                }
                                return null;
                              },
                            ),
                          ),
                          right: _buildField(
                            label: 'Account Password',
                            required: true,
                            child: InputTextField(
                              controller: _passwordCtrl,
                              hintText: 'Enter account password',
                              obscureText: _obscurePassword,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 20,
                                  color: secText,
                                ),
                                onPressed: () {
                                  setState(() => _obscurePassword = !_obscurePassword);
                                },
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Required';
                                if (v.length < 6) return 'At least 6 characters';
                                return null;
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Joining Date picker
                        _buildField(
                          label: 'Joining Date',
                          required: true,
                          child: GestureDetector(
                            onTap: _pickJoiningDate,
                            child: Container(
                              width: double.infinity,
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: priBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today_rounded, color: secText, size: 18),
                                  const SizedBox(width: 10),
                                  TextWidget(
                                    text: _joiningDate == null
                                        ? 'Select joining date'
                                        : '${_joiningDate!.day.toString().padLeft(2, '0')}/${_joiningDate!.month.toString().padLeft(2, '0')}/${_joiningDate!.year}',
                                    fontsize: bodyMedium,
                                    fontWeight: normal,
                                    color: _joiningDate == null ? hintColor : priText,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ── Submit button ─────────────────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: pri,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 2,
                    ),
                    icon: _submitting
                        ? const SizedBox(
                            width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_circle_rounded, size: 20),
                    label: Text(
                      _submitting ? 'Saving...' : 'Add Employee',
                      style: const TextStyle(fontSize: bodyLarge, fontWeight: semiBold),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────────
  Widget _dropdown<T>({
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    String? hintText,
  }) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: hintText != null
              ? Text(hintText, style: TextStyle(fontSize: bodyMedium, color: hintColor))
              : null,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
          style: TextStyle(fontSize: bodyMedium, color: priText, fontWeight: normal),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: secText),
          dropdownColor: priBg,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  Widget _sectionCard({required IconData icon, required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: pri, size: 20),
            const SizedBox(width: 8),
            TextWidget(text: title, fontsize: bodyLarge, fontWeight: semiBold, color: priText),
          ]),
          Divider(color: borderColor, height: 24),
          child,
        ],
      ),
    );
  }

  Widget _buildField({required String label, bool required = false, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Headingtextwidget(text1: label, text3: required ? '*' : null),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  Widget _fieldRow({required Widget left, required Widget right}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              const SizedBox(height: 16),
              right,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 16),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}
