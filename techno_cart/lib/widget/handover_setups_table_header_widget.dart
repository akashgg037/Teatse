import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

class HandoverSetupsTableHeaderWidget extends StatelessWidget {
  const HandoverSetupsTableHeaderWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: secBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: TextWidget(text: '# SETUP', fontsize: 12.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: TextWidget(text: 'OPERATION / SETUP NAME', fontsize: 12.5, fontWeight: bold, color: secText),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 135,
            child: TextWidget(text: 'STATUS', fontsize: 12.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: TextWidget(text: 'TIMINGS (START → END)', fontsize: 12.5, fontWeight: bold, color: secText),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: TextWidget(text: 'CYCLE TIME', fontsize: 12.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: TextWidget(text: 'HANDOVER REMARKS', fontsize: 12.5, fontWeight: bold, color: secText),
          ),
        ],
      ),
    );
  }
}
