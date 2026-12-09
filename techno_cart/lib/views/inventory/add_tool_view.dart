import 'package:flutter/material.dart';
import 'package:techno_cart/models/tool_master_model.dart';
import 'package:techno_cart/services/tool_master_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class AddToolView extends StatefulWidget {
  const AddToolView({super.key});

  @override
  State<AddToolView> createState() => _AddToolViewState();
}

class _AddToolViewState extends State<AddToolView> {
  final _formKey = GlobalKey<FormState>();

  final _productCtrl = TextEditingController();

  final List<TextEditingController> _codeCtrls = [];
  final List<TextEditingController> _nameCtrls = [];
  final List<TextEditingController> _typeCtrls = [];
  final List<TextEditingController> _qtyCtrls = [];
  final List<TextEditingController> _locCtrls = [];

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _addToolRow(); // start with one blank tool input row
  }

  @override
  void dispose() {
    _productCtrl.dispose();
    for (var ctrl in _codeCtrls) {
      ctrl.dispose();
    }
    for (var ctrl in _nameCtrls) {
      ctrl.dispose();
    }
    for (var ctrl in _typeCtrls) {
      ctrl.dispose();
    }
    for (var ctrl in _qtyCtrls) {
      ctrl.dispose();
    }
    for (var ctrl in _locCtrls) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _addToolRow() {
    setState(() {
      _codeCtrls.add(TextEditingController());
      _nameCtrls.add(TextEditingController());
      _typeCtrls.add(TextEditingController());
      _qtyCtrls.add(TextEditingController());
      _locCtrls.add(TextEditingController());
    });
  }

  void _removeToolRow(int index) {
    if (_codeCtrls.length <= 1) return;
    setState(() {
      _codeCtrls[index].dispose();
      _codeCtrls.removeAt(index);

      _nameCtrls[index].dispose();
      _nameCtrls.removeAt(index);

      _typeCtrls[index].dispose();
      _typeCtrls.removeAt(index);

      _qtyCtrls[index].dispose();
      _qtyCtrls.removeAt(index);

      _locCtrls[index].dispose();
      _locCtrls.removeAt(index);
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);

    final String productName = _productCtrl.text.trim();

    for (int i = 0; i < _codeCtrls.length; i++) {
      final tool = ToolMasterModel(
        code: _codeCtrls[i].text.trim().toUpperCase(),
        name: _nameCtrls[i].text.trim(),
        type: _typeCtrls[i].text.trim().isEmpty ? 'Other' : _typeCtrls[i].text.trim(),
        quantity: int.tryParse(_qtyCtrls[i].text.trim()) ?? 1,
        location: _locCtrls[i].text.trim().isEmpty ? 'N/A' : _locCtrls[i].text.trim(),
        condition: 'Good',
        status: 'In Stock',
      );

      await ToolMasterService.addTool(tool);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: 'Added ${_codeCtrls.length} tool(s) successfully!',
            fontsize: bodySmall,
            fontWeight: semiBold,
            color: Colors.white,
          ),
          backgroundColor: success,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Add Tools',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 5,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── PRODUCT KIT ASSIGNMENT CARD ──
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'Product Kit Assignment',
                      fontsize: titleMedium,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 16),
                    _buildField(
                      label: 'Assign to Product Kit',
                      required: true,
                      child: InputTextField(
                        controller: _productCtrl,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. Screw, CNC Part A, Gear',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── LIST OF TOOL ENTRIES ──
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _codeCtrls.length,
                separatorBuilder: (_, __) => const SizedBox(height: 20),
                itemBuilder: (context, index) {
                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row Header with Row Index and Delete Button
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextWidget(
                              text: 'Tool #${index + 1}',
                              fontsize: bodyLarge,
                              fontWeight: bold,
                              color: pri,
                            ),
                            if (_codeCtrls.length > 1)
                              IconButton(
                                icon: Icon(Icons.delete_outline_rounded, color: error, size: 22),
                                onPressed: () => _removeToolRow(index),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Row 1: Tool Code & Tool Name
                        Row(
                          children: [
                            Expanded(
                              flex: 1,
                              child: _buildField(
                                label: 'Tool Code',
                                required: true,
                                child: InputTextField(
                                  controller: _codeCtrls[index],
                                  enabled: true,
                                  isValidatorEnable: true,
                                  hintText: 'e.g. TL-008',
                                  validator: (v) {
                                    if (v == null || v.isEmpty) return 'Required';
                                    if (!RegExp(r'^TL-\d{3,4}$').hasMatch(v.trim().toUpperCase())) {
                                      return 'Use TL-XXX format (e.g., TL-008)';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 2,
                              child: _buildField(
                                label: 'Tool Name',
                                required: true,
                                child: InputTextField(
                                  controller: _nameCtrls[index],
                                  enabled: true,
                                  isValidatorEnable: true,
                                  hintText: 'e.g. Claw Hammer',
                                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Row 2: Tool Type, Quantity, & Storage Location
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: _buildField(
                                label: 'Tool Type',
                                required: true,
                                child: InputTextField(
                                  controller: _typeCtrls[index],
                                  enabled: true,
                                  isValidatorEnable: true,
                                  hintText: 'e.g. Manual',
                                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 1,
                              child: _buildField(
                                label: 'Quantity',
                                required: true,
                                child: InputTextField(
                                  controller: _qtyCtrls[index],
                                  enabled: true,
                                  isValidatorEnable: true,
                                  hintText: 'Qty',
                                  keyboardType: TextInputType.number,
                                  validator: (v) {
                                    if (v == null || v.isEmpty) return 'Required';
                                    final val = int.tryParse(v.trim());
                                    if (val == null || val < 0) return 'Invalid';
                                    return null;
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: _buildField(
                                label: 'Storage Location',
                                required: false,
                                child: InputTextField(
                                  controller: _locCtrls[index],
                                  enabled: true,
                                  isValidatorEnable: false,
                                  hintText: 'e.g. Rack B-3, Box H-2',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Add More Tool Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _addToolRow,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: pri,
                    side: BorderSide(color: pri, style: BorderStyle.solid, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: TextWidget(text: 'Add More Tool', fontsize: bodyMedium, fontWeight: bold, color: pri),
                ),
              ),
              const SizedBox(height: 24),

              // Final Submit Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _submitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : TextWidget(text: 'Add Tools', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({required String label, required bool required, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Headingtextwidget(text1: label, text3: required ? '*' : null),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}
