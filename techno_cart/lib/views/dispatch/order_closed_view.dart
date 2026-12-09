import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class OrderClosedView extends StatefulWidget {
  const OrderClosedView({super.key});

  @override
  State<OrderClosedView> createState() => _OrderClosedViewState();
}

class _OrderClosedViewState extends State<OrderClosedView> {
  bool _submitting = false;

  void _submit() {
    setState(() => _submitting = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (_) => false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Order Closed',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 8,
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
                    text: 'Step 24 of 24 — Order Closed',
                    fontsize: bodyMedium,
                    fontWeight: semiBold,
                    color: pri,
                  ),
                  const SizedBox(height: 12),
                  const StepProgressWidget(currentStep: 24, compact: true),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: success.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_circle_rounded, size: 64, color: success),
                  ),
                  const SizedBox(height: 20),
                  TextWidget(
                    text: 'Order ORD-001 Closed successfully 🎉',
                    fontsize: headlinelittleSmall,
                    fontWeight: bold,
                    color: priText,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  TextWidget(
                    text: 'All 24 manufacturing steps, quality inspection checks, tax invoice, logistics handover and tracking parameters have been successfully logged in ERP.',
                    fontsize: bodyMedium,
                    fontWeight: normal,
                    color: secText,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  GestureDetector(
                    onTap: _submitting ? null : _submit,
                    child: BttnIconWidget(
                      height: 50,
                      width: double.infinity,
                      containerColor: pri,
                      text: 'Return to Dashboard',
                      icon: Icons.dashboard_rounded,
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
