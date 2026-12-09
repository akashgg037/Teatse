import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class TransportHandoverView extends StatefulWidget {
  const TransportHandoverView({super.key});

  @override
  State<TransportHandoverView> createState() => _TransportHandoverViewState();
}

class _TransportHandoverViewState extends State<TransportHandoverView> {
  bool _signed = false;
  bool _submitting = false;

  void _submit() {
    if (!_signed) return;
    setState(() => _submitting = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/dispatch/tracking');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Transport Handover',
      userName: 'Store Manager',
      userRole: 'store_manager',
      selectedIndex: 8,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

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
                  TextWidget(text: 'Logistics Handover Confirmation', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
                  const SizedBox(height: 12),
                  TextWidget(
                    text: 'Ensure the driver has signed the printed Delivery Challan copies and physical goods are loaded.',
                    fontsize: bodySmall,
                    fontWeight: normal,
                    color: secText,
                  ),
                  const SizedBox(height: 24),
                  CheckboxListTile(
                    value: _signed,
                    activeColor: pri,
                    title: TextWidget(text: 'I verify that the vehicle driver has signed the handover receipt.', fontsize: bodyMedium, fontWeight: semiBold, color: priText),
                    onChanged: (val) => setState(() => _signed = val ?? false),
                  ),
                  const SizedBox(height: 28),
                  GestureDetector(
                    onTap: _signed && !_submitting ? _submit : null,
                    child: BttnIconWidget(
                      height: 50,
                      width: double.infinity,
                      containerColor: _signed ? pri : hintColor,
                      text: _submitting ? 'Confirming...' : 'Confirm Handover & Set Tracking Details',
                      icon: Icons.local_shipping_rounded,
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
