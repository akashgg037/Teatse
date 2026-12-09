import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';

class PackingView extends StatefulWidget {
  const PackingView({super.key});

  @override
  State<PackingView> createState() => _PackingViewState();
}

class _PackingViewState extends State<PackingView> {
  final _boxController = TextEditingController(text: '10');
  final _pkgController = TextEditingController(text: 'Bubble wrap + Corrugated box');
  bool _submitting = false;

  @override
  void dispose() {
    _boxController.dispose();
    _pkgController.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _submitting = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/quality/fg-store');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Packing',
      userName: 'Store Manager',
      userRole: 'store_manager',
      selectedIndex: 7,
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
                    text: 'Step 17 of 24 — Packing & Labeling',
                    fontsize: bodyMedium,
                    fontWeight: semiBold,
                    color: pri,
                  ),
                  const SizedBox(height: 12),
                  const StepProgressWidget(currentStep: 17, compact: true),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(text: 'Box Packaging Specifications', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
                  const SizedBox(height: 20),
                  Headingtextwidget(text1: 'Total Boxes Packed', text3: '*'),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _boxController,
                    hintText: 'e.g. 10',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 16),
                  Headingtextwidget(text1: 'Packaging Materials Used', text3: '*'),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _pkgController,
                    hintText: 'e.g. Cardboard Box',
                  ),
                  const SizedBox(height: 28),
                  GestureDetector(
                    onTap: _submitting ? null : _submit,
                    child: BttnIconWidget(
                      height: 50,
                      width: double.infinity,
                      containerColor: pri,
                      text: _submitting ? 'Printing Labels...' : 'Approve Packing & Move to FG Store',
                      icon: Icons.qr_code_scanner_rounded,
                      txtColor: Colors.white,
                      iconColor: Colors.white,
                      fontSize: bodyMedium,
                      iconSize: 18,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
