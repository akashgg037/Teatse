import 'package:flutter/material.dart';
import 'package:techno_cart/widget/text_widget.dart';

void showCustomErrorDialog(
  BuildContext context, {
  required String title,
  required dynamic error,
}) {
  String cleanMsg = error.toString();
  cleanMsg = cleanMsg.replaceAll('API Connection Error:', '');
  cleanMsg = cleanMsg.replaceAll('Exception:', '');
  cleanMsg = cleanMsg.replaceAll('ClientException:', '');
  cleanMsg = cleanMsg.trim();

  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (alertCtx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 10,
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row with Red Icon
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFEE2E2), // Soft red background
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDC2626), // Primary red icon
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: TextWidget(
                    text: title,
                    fontsize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Clean Error Description Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: TextWidget(
                text: cleanMsg,
                fontsize: 13.5,
                color: const Color(0xFF334155),
                maxline: 8,
                oflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 20),

            // Action Button
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                height: 38,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                  ),
                  onPressed: () => Navigator.pop(alertCtx),
                  child: const Text(
                    'OK',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
