import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';

class FinishedGoodsStoreView extends StatefulWidget {
  const FinishedGoodsStoreView({super.key});

  @override
  State<FinishedGoodsStoreView> createState() => _FinishedGoodsStoreViewState();
}

class _FinishedGoodsStoreViewState extends State<FinishedGoodsStoreView> {
  final _rackController = TextEditingController(text: 'RACK-C3');
  bool _submitting = false;

  @override
  void dispose() {
    _rackController.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _submitting = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/dispatch');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Finished Goods Store',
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
                    text: 'Step 18 of 24 — Finished Goods Store Location Placement',
                    fontsize: bodyMedium,
                    fontWeight: semiBold,
                    color: pri,
                  ),
                  const SizedBox(height: 12),
                  const StepProgressWidget(currentStep: 18, compact: true),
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
                  TextWidget(text: 'Warehouse Location Assignment', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
                  const SizedBox(height: 20),
                  Headingtextwidget(text1: 'Assigned Rack / Bin Number', text3: '*'),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _rackController,
                    hintText: 'e.g. RACK-A1',
                  ),
                  const SizedBox(height: 28),
                  GestureDetector(
                    onTap: _submitting ? null : _submit,
                    child: BttnIconWidget(
                      height: 50,
                      width: double.infinity,
                      containerColor: pri,
                      text: _submitting ? 'Registering Location...' : 'Confirm Placement & Release to Dispatch',
                      icon: Icons.warehouse_rounded,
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
