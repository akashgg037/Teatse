import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

class StepProgressWidget extends StatelessWidget {
  final int currentStep; // 1–24
  final bool compact;
  final double? customProgress; // 0.0 to 1.0
  final String? customLabel;

  const StepProgressWidget({
    super.key,
    required this.currentStep,
    this.compact = false,
    this.customProgress,
    this.customLabel,
  });

  static String getStepLabel(int step) {
    if (step < 1 || step > 24) return '';
    return _stepLabels[step - 1].replaceAll('\n', ' ');
  }

  static const List<String> _stepLabels = [
    'Purchase\nOrder', 'Order\nEntry', 'Production\nPlanning',
    'Check Raw\nMaterial', 'Purchase\nRaw Material', 'Check\nTool Kit',
    'Purchase\nTool Kit', 'Gen. Slip', 'Store\nIssue',
    'Cutting\nArea', 'Machine\nSetup', 'Material\nLoad',
    'Machine\nProgram', 'Production\nStart', 'Finished\nGoods',
    'Quality\nInspection', 'Packing', 'FG Store',
    'Dispatch', 'Delivery\nChallan', 'Tax\nInvoice',
    'Transport\nHandover', 'Tracking', 'Order\nClosed',
  ];

  @override
  Widget build(BuildContext context) {
    if (compact) return _buildCompact();
    return _buildFull();
  }

  Widget _buildCompact() {
    final double progressVal = (customProgress != null)
        ? customProgress!.clamp(0.0, 1.0)
        : (currentStep / 24).clamp(0.0, 1.0);

    final String labelText = customLabel ??
        (currentStep >= 1 && currentStep <= 24
            ? _stepLabels[currentStep - 1].replaceAll('\n', ' ')
            : '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progressVal,
            backgroundColor: borderColor,
            valueColor: AlwaysStoppedAnimation<Color>(progressVal >= 1.0 ? success : pri),
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: TextWidget(
                text: labelText,
                fontsize: 11,
                fontWeight: medium,
                color: secText,
                oflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFull() {
    return SizedBox(
      height: 80,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: 24,
        itemBuilder: (_, i) {
          final step = i + 1;
          final isDone = step < currentStep;
          final isCurrent = step == currentStep;
          final isPending = step > currentStep;

          final color = isDone
              ? success
              : isCurrent
                  ? pri
                  : borderColor;

          return Row(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: isCurrent ? 32 : 24,
                    height: isCurrent ? 32 : 24,
                    decoration: BoxDecoration(
                      color: isDone ? success : isCurrent ? pri : priBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2),
                      boxShadow: isCurrent
                          ? [BoxShadow(color: pri.withOpacity(0.3), blurRadius: 8)]
                          : [],
                    ),
                    child: Center(
                      child: isDone
                          ? const Icon(Icons.check, size: 14, color: Colors.white)
                          : TextWidget(
                              text: '$step',
                              fontsize: 10,
                              fontWeight: semiBold,
                              color: isCurrent ? Colors.white : hintColor,
                              textAlign: TextAlign.center,
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 52,
                    child: TextWidget(
                      text: _stepLabels[i],
                      fontsize: 9,
                      fontWeight: isPending ? normal : semiBold,
                      color: isPending ? hintColor : isCurrent ? pri : success,
                      textAlign: TextAlign.center,
                      maxline: 2,
                      oflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (i < 23)
                Container(
                  width: 16,
                  height: 2,
                  margin: const EdgeInsets.only(bottom: 24),
                  color: isDone ? success : borderColor,
                ),
            ],
          );
        },
      ),
    );
  }
}
