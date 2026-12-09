
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';


class Headingtextwidget extends StatelessWidget {
  final String? text1;
  final String? text2;
  final String? text3;

  const Headingtextwidget({super.key, this.text1, this.text2, this.text3});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (text1 != null)
          TextWidget(
            text: text1,
            fontWeight: semiBold,
            fontsize: titleSmall,
          ),
        if (text3 != null && text3!.isNotEmpty) ...[
          const SizedBox(width: 4),
          TextWidget(
            text: text3,
            fontWeight: semiBold,
            fontsize: titleSmall,
            color: Colors.red,
          ),
        ],
        if (text2 != null) ...[
          const SizedBox(width: 8),
          Tooltip(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Colors.black),
            excludeFromSemantics: true,
            margin: const EdgeInsets.all(10),
            preferBelow: false,
            verticalOffset: 0,
            textAlign: TextAlign.justify,
            message: '''$text2''',
            child: const Icon(
              CupertinoIcons.question_circle,
            ),
          ),
        ],
      ],
    );
  }
}
