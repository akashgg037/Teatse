import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

class LotDetailsInfoStripWidget extends StatelessWidget {
  final String machineDisplay;
  final String rawMaterialDisplay;
  final String toolsDisplay;
  final int totalLotQty;
  final int totalCompletedPcs;
  final int remainingQty;
  final int goodQty;
  final int totalScrapPcs;
  final int spareQty;

  const LotDetailsInfoStripWidget({
    super.key,
    required this.machineDisplay,
    required this.rawMaterialDisplay,
    required this.toolsDisplay,
    required this.totalLotQty,
    required this.totalCompletedPcs,
    required this.remainingQty,
    required this.goodQty,
    required this.totalScrapPcs,
    this.spareQty = 0,
  });

  String _formatTools(String toolsStr) {
    if (toolsStr.isEmpty) return 'None';
    if (!toolsStr.trim().startsWith('[')) return toolsStr;
    try {
      final List<dynamic> parsed = jsonDecode(toolsStr);
      if (parsed.isEmpty) return 'None';
      final names = <String>[];
      for (final item in parsed) {
        if (item is Map) {
          final code = item['code']?.toString().trim();
          final name = item['name']?.toString().trim();
          final qty = item['qty']?.toString();
          String displayName = '';
          if (code != null && code.isNotEmpty && name != null && name.isNotEmpty && code != name) {
            displayName = '$code ($name)';
          } else if (code != null && code.isNotEmpty) {
            displayName = code;
          } else if (name != null && name.isNotEmpty) {
            displayName = name;
          } else {
            displayName = 'Tool';
          }
          if (qty != null && qty != '1' && qty != '0') {
            displayName += ' x$qty';
          }
          names.add(displayName);
        } else if (item != null) {
          names.add(item.toString());
        }
      }
      return names.isNotEmpty ? names.join(' • ') : 'None';
    } catch (_) {
      return toolsStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedTools = _formatTools(toolsDisplay);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: secBg.withOpacity(0.35),
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Wrap(
        spacing: 20,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Machine Info
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.precision_manufacturing_outlined, size: 16, color: pri),
              const SizedBox(width: 5),
              TextWidget(text: 'MACHINE: ', fontsize: 12, fontWeight: bold, color: secText),
              TextWidget(
                text: machineDisplay,
                fontsize: 13,
                fontWeight: bold,
                color: machineDisplay != 'Not Assigned' ? priText : hintColor,
              ),
            ],
          ),

          // Raw Material Info
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.category_outlined, size: 16, color: success),
              const SizedBox(width: 5),
              TextWidget(text: 'RAW MATERIAL: ', fontsize: 12, fontWeight: bold, color: secText),
              TextWidget(
                text: rawMaterialDisplay,
                fontsize: 13,
                fontWeight: bold,
                color: priText,
              ),
            ],
          ),

          // Tools Info (Using Wrap so all tools are displayed completely across lines without truncation or overflow)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.build_outlined, size: 16, color: warn),
              const SizedBox(width: 5),
              TextWidget(text: 'TOOLS: ', fontsize: 12, fontWeight: bold, color: secText),
              TextWidget(
                text: formattedTools,
                fontsize: 13,
                fontWeight: bold,
                color: priText,
              ),
            ],
          ),

          // Quantity Summary Breakdown
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.numbers_outlined, size: 16, color: pri),
              const SizedBox(width: 5),
              TextWidget(text: 'QTY SUMMARY: ', fontsize: 12, fontWeight: bold, color: secText),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: borderColor),
                ),
                child: TextWidget(
                  text: spareQty > 0
                      ? 'Total: $totalLotQty • Done: $totalCompletedPcs • Rem: $remainingQty • Good: $goodQty • Scrap: $totalScrapPcs • Spare: +$spareQty Pcs'
                      : 'Total: $totalLotQty • Done: $totalCompletedPcs • Rem: $remainingQty • Good: $goodQty • Scrap: $totalScrapPcs',
                  fontsize: 12,
                  fontWeight: bold,
                  color: priText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
