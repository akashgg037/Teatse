import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/services/tool_service.dart';
import 'package:techno_cart/services/tool_master_service.dart';
import 'package:techno_cart/models/tool_model.dart';
import 'package:techno_cart/models/tool_master_model.dart';

class ToolkitCheckView extends StatefulWidget {
  const ToolkitCheckView({super.key});

  @override
  State<ToolkitCheckView> createState() => _ToolkitCheckViewState();
}

class _ToolkitCheckViewState extends State<ToolkitCheckView> {
  List<ToolKitModel> _kits = [];
  List<ToolMasterModel> _tools = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadKits();
  }

  Future<void> _loadKits() async {
    final data = await ToolService.getToolKits();
    final tools = await ToolMasterService.getTools();
    if (mounted) {
      setState(() {
        _kits = data;
        _tools = tools;
        _loading = false;
      });
    }
  }

  bool _isToolAvailable(ToolKitItemModel t) {
    try {
      final master = _tools.firstWhere((m) => m.code == t.toolCode);
      return master.status == 'In Stock';
    } catch (_) {
      return false;
    }
  }

  bool get _hasShortage => _kits.any((kit) => kit.tools.any((t) => !_isToolAvailable(t)));

  void _proceed() {
    if (_hasShortage) {
      Navigator.pushNamed(context, '/inventory/kit-purchase');
    } else {
      Navigator.pushNamed(context, '/production/slip');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasShortage = _hasShortage;

    return AppShell(
      pageTitle: 'Tool Kit Check',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 4,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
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
                          text: 'Step 6 of 24 — Check Tool Kit',
                          fontsize: bodyMedium,
                          fontWeight: semiBold,
                          color: pri,
                        ),
                        const SizedBox(height: 12),
                        const StepProgressWidget(currentStep: 6, compact: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: 'Required Tool Kits Status', fontsize: titleMedium, fontWeight: bold, color: priText),
                        const SizedBox(height: 16),
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _kits.length,
                          separatorBuilder: (_, __) => const Divider(),
                          itemBuilder: (_, i) {
                            final k = _kits[i];
                            final total = k.tools.length;
                            final available = k.tools.where((t) => _isToolAvailable(t)).length;
                            final isAllAvailable = total == available;

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        TextWidget(text: '${k.productName} Tool Kit', fontsize: bodyMedium, fontWeight: semiBold, color: priText),
                                        TextWidget(text: 'Total Tools: $total | Available: $available', fontsize: bodySmall, fontWeight: normal, color: secText),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: (isAllAvailable ? success : error).withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: TextWidget(
                                          text: isAllAvailable ? 'In Stock' : 'Missing Tools',
                                          fontsize: 10,
                                          fontWeight: semiBold,
                                          color: isAllAvailable ? success : error,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        GestureDetector(
                          onTap: _proceed,
                          child: BttnIconWidget(
                            height: 50,
                            width: double.infinity,
                            containerColor: hasShortage ? error : success,
                            text: hasShortage ? 'Procure / Request Tool Kits (Step 7)' : 'All Tools Available — Generate Production Slip (Step 8)',
                            icon: Icons.arrow_forward_rounded,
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
