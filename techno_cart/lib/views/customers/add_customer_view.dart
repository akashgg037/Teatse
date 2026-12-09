import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/gst_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class AddCustomerView extends StatefulWidget {
  const AddCustomerView({super.key});

  @override
  State<AddCustomerView> createState() => _AddCustomerViewState();
}

class _AddCustomerViewState extends State<AddCustomerView> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl           = TextEditingController();
  final _gstCtrl            = TextEditingController();
  final _panCtrl            = TextEditingController();
  final _contactCtrl        = TextEditingController();
  final _mobileCtrl         = TextEditingController();
  final _emailCtrl          = TextEditingController();
  final _addressCtrl        = TextEditingController();

  // Bank Details Controllers
  final _bankNameCtrl       = TextEditingController();
  final _bankAccountNoCtrl  = TextEditingController();
  final _bankIfscCtrl       = TextEditingController();
  final _bankBranchCtrl     = TextEditingController();
  final _bankAccountTypeCtrl = TextEditingController(text: 'Current');
  String _partyType = 'Customer';

  bool _fetchingGst = false;
  bool _submitting = false;
  String? _gstStatus;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _gstCtrl.dispose();
    _panCtrl.dispose();
    _contactCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccountNoCtrl.dispose();
    _bankIfscCtrl.dispose();
    _bankBranchCtrl.dispose();
    _bankAccountTypeCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchGstDetails() async {
    final rawInput = _gstCtrl.text.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (rawInput.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter at least 10 characters (GSTIN or PAN).'),
          backgroundColor: error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    setState(() => _fetchingGst = true);

    try {
      final details = await GstService.fetchGstDetails(rawInput);

      if (mounted) {
        setState(() {
          // Reflect auto-corrected GSTIN if returned
          if (details.gstin.isNotEmpty) {
            _gstCtrl.text = details.gstin;
          }
          if (details.companyName.isNotEmpty) {
            _nameCtrl.text = details.companyName;
          }
          if (details.panNumber.isNotEmpty) {
            _panCtrl.text = details.panNumber;
          }
          if (details.address != null && details.address!.isNotEmpty) {
            _addressCtrl.text = details.address!;
          }
          _gstStatus = details.status;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    details.companyName.isNotEmpty
                        ? 'Details auto-filled for ${details.companyName} (${details.status ?? 'Active'})'
                        : 'PAN auto-filled (${details.panNumber})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        // Fallback: derive PAN directly if at least 10 chars
        if (rawInput.length >= 10 && _panCtrl.text.isEmpty) {
          setState(() {
            _panCtrl.text = rawInput.length >= 12 ? rawInput.substring(2, 12) : rawInput.substring(0, 10);
          });
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('GST Lookup: ${e.toString()}'),
            backgroundColor: error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _fetchingGst = false);
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final customer = CustomerModel(
        customerId: CustomerService.generateId(),
        name: _nameCtrl.text.trim(),
        gstNumber: _gstCtrl.text.trim().isEmpty ? null : _gstCtrl.text.trim().toUpperCase(),
        panNumber: _panCtrl.text.trim().isEmpty ? null : _panCtrl.text.trim().toUpperCase(),
        contactPerson: _contactCtrl.text.trim().isEmpty ? null : _contactCtrl.text.trim(),
        mobile: _mobileCtrl.text.trim(),
        email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        address: _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
        bankName: _bankNameCtrl.text.trim().isEmpty ? null : _bankNameCtrl.text.trim(),
        bankAccountNo: _bankAccountNoCtrl.text.trim().isEmpty ? null : _bankAccountNoCtrl.text.trim(),
        bankIfsc: _bankIfscCtrl.text.trim().isEmpty ? null : _bankIfscCtrl.text.trim().toUpperCase(),
        bankBranch: _bankBranchCtrl.text.trim().isEmpty ? null : _bankBranchCtrl.text.trim(),
        bankAccountType: _bankAccountTypeCtrl.text.trim().isEmpty ? null : _bankAccountTypeCtrl.text.trim(),
        createdAt: DateTime.now(),
        type: _partyType,
      );

      await CustomerService.addCustomer(customer);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
              const SizedBox(width: 8),
              Text('${customer.name} added successfully!'),
            ]),
            backgroundColor: success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        Navigator.pop(context, true); // Return true to trigger reload
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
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
      pageTitle: 'Add Party',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 1,
      onBack: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/customers');
        }
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Unified Party Information Card ───────────────────────────
              _sectionCard(
                icon: Icons.business_rounded,
                title: 'Party Information',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 0. Party Type Selection Row
                    _fieldRow(
                      left: _buildField(
                        label: 'Party Type',
                        required: true,
                        child: DropdownButtonFormField<String>(
                          value: _partyType,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: lightBg,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Customer', child: Text('Customer', style: TextStyle(fontSize: 13))),
                            DropdownMenuItem(value: 'Supplier', child: Text('Supplier / Vendor', style: TextStyle(fontSize: 13))),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _partyType = v;
                              });
                            }
                          },
                        ),
                      ),
                      right: const SizedBox(),
                    ),
                    const SizedBox(height: 16),
                    // 1. GST Number + Party / Company Name (Single Row)
                    _fieldRow(
                      left: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Headingtextwidget(text1: 'GST Number'),
                              if (_gstStatus != null) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: success.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: success.withOpacity(0.3)),
                                  ),
                                  child: TextWidget(
                                    text: _gstStatus!,
                                    fontsize: 11,
                                    fontWeight: bold,
                                    color: success,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: InputTextField(
                                  controller: _gstCtrl,
                                  hintText: 'e.g. 22AAAAA0000A1Z5',
                                  onChanged: (val) {
                                    // Auto-derive PAN as user types 15 chars
                                    if (val.trim().length >= 12 && _panCtrl.text.isEmpty) {
                                      _panCtrl.text = val.trim().substring(2, 12).toUpperCase();
                                    }
                                  },
                                  validator: (v) {
                                    if (v != null && v.isNotEmpty && v.trim().length != 15) {
                                      return 'GST must be 15 characters';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 46,
                                child: ElevatedButton.icon(
                                  onPressed: _fetchingGst ? null : _fetchGstDetails,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: pri,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    elevation: 0,
                                  ),
                                  icon: _fetchingGst
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                        )
                                      : const Icon(Icons.bolt_rounded, size: 16),
                                  label: Text(
                                    _fetchingGst ? 'Fetching...' : 'Get Details',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      right: _buildField(
                        label: 'Party / Company Name',
                        required: true,
                        child: InputTextField(
                          controller: _nameCtrl,
                          hintText: 'e.g. Reliance Industries Ltd',
                          validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. Contact Person + PAN Number + Mobile Number (Single Row)
                    _threeFieldRow(
                      first: _buildField(
                        label: 'Contact Person',
                        child: InputTextField(
                          controller: _contactCtrl,
                          hintText: 'e.g. Raj Sharma',
                        ),
                      ),
                      second: _buildField(
                        label: 'PAN Number',
                        child: InputTextField(
                          controller: _panCtrl,
                          hintText: 'e.g. AAAAA0000A',
                          validator: (v) {
                            if (v != null && v.isNotEmpty && v.trim().length != 10) {
                              return 'PAN must be 10 characters';
                            }
                            return null;
                          },
                        ),
                      ),
                      third: _buildField(
                        label: 'Mobile Number',
                        required: true,
                        child: InputTextField(
                          controller: _mobileCtrl,
                          hintText: 'e.g. 9876543210',
                          keyboardType: TextInputType.phone,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Required';
                            if (v.length < 10) return 'Enter valid mobile';
                            return null;
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3. Email
                    _buildField(
                      label: 'Email Address',
                      child: InputTextField(
                        controller: _emailCtrl,
                        hintText: 'e.g. contact@company.com',
                        keyboardType: TextInputType.emailAddress,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Address Details Card ────────────────────────────────────
              _sectionCard(
                icon: Icons.location_on_rounded,
                title: 'Address Details',
                child: Column(
                  children: [
                    _buildField(
                      label: 'Address',
                      child: InputTextField(
                        controller: _addressCtrl,
                        hintText: 'Full address including building, street, city, state & pincode',
                        maxLines: 3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Party Bank Account Details Card ─────────────────────────
              _sectionCard(
                icon: Icons.account_balance_rounded,
                title: 'Party Bank Account Details',
                child: Column(
                  children: [
                    _fieldRow(
                      left: _buildField(
                        label: 'Bank Name',
                        child: InputTextField(
                          controller: _bankNameCtrl,
                          hintText: 'e.g. HDFC Bank',
                        ),
                      ),
                      right: _buildField(
                        label: 'Account Number',
                        child: InputTextField(
                          controller: _bankAccountNoCtrl,
                          hintText: 'e.g. 50200012345678',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _fieldRow(
                      left: _buildField(
                        label: 'IFSC Code',
                        child: InputTextField(
                          controller: _bankIfscCtrl,
                          hintText: 'e.g. HDFC0001234',
                        ),
                      ),
                      right: _buildField(
                        label: 'Branch',
                        child: InputTextField(
                          controller: _bankBranchCtrl,
                          hintText: 'e.g. Andheri East, Mumbai',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildField(
                      label: 'Account Type',
                      child: InputTextField(
                        controller: _bankAccountTypeCtrl,
                        hintText: 'e.g. Current / Savings',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Submit button ───────────────────────────────────────────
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
                    _submitting ? 'Saving...' : 'Add Party',
                    style: const TextStyle(fontSize: bodyLarge, fontWeight: semiBold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Widget _sectionCard({required IconData icon, required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
        border: Border.all(color: borderColor),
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

  Widget _threeFieldRow({
    required Widget first,
    required Widget second,
    required Widget third,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 750) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              const SizedBox(height: 16),
              second,
              const SizedBox(height: 16),
              third,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 16),
            Expanded(child: second),
            const SizedBox(width: 16),
            Expanded(child: third),
          ],
        );
      },
    );
  }
}
