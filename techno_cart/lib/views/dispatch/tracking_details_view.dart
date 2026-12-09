import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';

class TrackingDetailsView extends StatefulWidget {
  const TrackingDetailsView({super.key});

  @override
  State<TrackingDetailsView> createState() => _TrackingDetailsViewState();
}

class _TrackingDetailsViewState extends State<TrackingDetailsView> {
  final _lrController = TextEditingController();
  final _trackingController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _lrController.dispose();
    _trackingController.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _submitting = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/dispatch/closed');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Tracking Details',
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
                  TextWidget(text: 'Consignment Tracking Setup', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
                  const SizedBox(height: 20),
                  Headingtextwidget(text1: 'Lorry Receipt (LR) Number', text3: '*'),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _lrController,
                    hintText: 'e.g. LR-123456',
                  ),
                  const SizedBox(height: 16),
                  Headingtextwidget(text1: 'GPS / Shipping Tracking ID', text3: '*'),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _trackingController,
                    hintText: 'e.g. TRK-990088',
                  ),
                  const SizedBox(height: 28),
                  GestureDetector(
                    onTap: _submitting ? null : _submit,
                    child: BttnIconWidget(
                      height: 50,
                      width: double.infinity,
                      containerColor: pri,
                      text: _submitting ? 'Sending Notifications...' : 'Save Tracking & Send Customer SMS/Email',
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
          ],
        ),
      ),
    );
  }
}
