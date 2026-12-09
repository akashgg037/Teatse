import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';

class PurchaseToolkitView extends StatefulWidget {
  const PurchaseToolkitView({super.key});

  @override
  State<PurchaseToolkitView> createState() => _PurchaseToolkitViewState();
}

class _PurchaseToolkitViewState extends State<PurchaseToolkitView> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    await Future.delayed(const Duration(seconds: 1)); // Mock requisition API delay

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tool kit requisition slip generated. Forwarding to Production Slip.')),
      );
      Navigator.pushReplacementNamed(context, '/production/slip');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Purchase Tool Kit',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 4,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: 'Step 7 of 24 — Purchase / Requisition Tool Kit',
                    fontsize: bodyMedium,
                    fontWeight: semiBold,
                    color: pri,
                  ),
                  const SizedBox(height: 12),
                  const StepProgressWidget(currentStep: 7, compact: true),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: 'Requisition Missing Tool Kit', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: error.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: error, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextWidget(
                              text: 'Unavailable Tool: Drill Bit Set B (Required for ORD-003)',
                              fontsize: bodySmall,
                              fontWeight: semiBold,
                              color: error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Headingtextwidget(text1: 'Tool Kit Name'),
                    const SizedBox(height: 8),
                    const InputTextField(
                      controller: null,
                      hintText: 'Drill Bit Set B',
                      enabled: false,
                    ),
                    const SizedBox(height: 16),
                    Headingtextwidget(text1: 'Justification / Remarks', text3: '*'),
                    const SizedBox(height: 8),
                    InputTextField(
                      controller: _reasonController,
                      hintText: 'e.g. Current kit worn out. Require immediate replacement.',
                      validator: (val) => val == null || val.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 28),
                    GestureDetector(
                      onTap: _submitting ? null : _submit,
                      child: BttnIconWidget(
                        height: 50,
                        width: double.infinity,
                        containerColor: pri,
                        text: _submitting ? 'Requesting...' : 'Raise Requisition & Proceed',
                        icon: Icons.send_rounded,
                        txtColor: Colors.white,
                        iconColor: Colors.white,
                        fontSize: bodyMedium,
                        iconSize: 18,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
