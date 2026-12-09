import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

class StatCardWidget extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;
  final VoidCallback? onTap;

  const StatCardWidget({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(color: shadowColor, blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: color, size: 18),
                  ),
                  if (onTap != null)
                    Icon(Icons.arrow_forward_ios_rounded, size: 14, color: hintColor),
                ],
              ),
              const SizedBox(height: 4),
              TextWidget(
                text: value,
                fontsize: titleMedium,
                fontWeight: bold,
                color: priText,
              ),
              TextWidget(
                text: title,
                fontsize: bodySmall,
                fontWeight: medium,
                color: secText,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                TextWidget(
                  text: subtitle!,
                  fontsize: bodySmall,
                  fontWeight: normal,
                  color: color,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
