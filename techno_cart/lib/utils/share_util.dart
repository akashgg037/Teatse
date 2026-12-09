import 'dart:convert';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:techno_cart/services/api_service.dart';

/// Shares a document PDF via WhatsApp, Email or Direct Download.
/// [title] — the document title (e.g. "Purchase Invoice - TH/PI/26-27/1")
/// [htmlContent] — the full HTML content of the document
/// [mode] — 'whatsapp', 'email', or 'download'
/// [recipientEmail] — optional default recipient email for direct email dispatch
Future<void> shareDocumentPdf(
  BuildContext context,
  String title,
  String htmlContent,
  String mode, {
  String? recipientEmail,
}) async {
  final scaffoldMessenger = ScaffoldMessenger.of(context);

  scaffoldMessenger.hideCurrentSnackBar();
  scaffoldMessenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
          const SizedBox(width: 12),
          Text(mode == 'download' ? 'Generating and downloading PDF...' : 'Generating PDF for $mode...'),
        ],
      ),
      duration: const Duration(seconds: 20),
      backgroundColor: mode == 'whatsapp'
          ? const Color(0xFF25D366)
          : mode == 'email'
              ? const Color(0xFF3498DB)
              : const Color(0xFF0A2F59),
    ),
  );

  // Wrap the HTML content with proper page styles for PDF generation
  final wrappedHtml = '''
<div style="background: #fff; color: #111; font-family: Arial, sans-serif; font-size: 11px;">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  .outer { border: 2px solid #000; max-width: 800px; margin: 0 auto; padding: 12px; background: #fff; }
  .hdr { display: flex; align-items: center; justify-content: space-between; padding: 8px 6px; border-bottom: 1px solid #000; }
  .title { font-size: 20px; font-weight: bold; color: #111; text-align: center; flex: 1; }
  .inv-meta { font-size: 10px; line-height: 1.7; }
  .inv-meta td:first-child { font-weight: bold; padding-right: 6px; white-space: nowrap; }
  .two-col { display: flex; border-bottom: 1px solid #000; }
  .two-col > div { flex: 1; padding: 10px 14px; }
  .two-col > div:first-child { border-right: 1px solid #000; }
  .sec-label { background: #F4EBDE; color: #111; font-weight: bold; font-size: 10px; padding: 4px 8px; margin: -10px -14px 8px -14px; }
  .cust-name { font-size: 13px; font-weight: bold; margin: 4px 0; }
  .info-row { font-size: 10px; line-height: 1.7; }
  .info-row td:first-child { font-weight: bold; min-width: 65px; }
  table.items { width: 100%; border-collapse: collapse; font-size: 10px; }
  table.items th { background: #F4EBDE; color: #111; padding: 7px 8px; font-weight: bold; border: 1px solid #111; }
  table.items td { padding: 7px 8px; border: 1px solid #ccc; vertical-align: top; }
  table.items tr:nth-child(even) td { background: #F7FBF9; }
  .summary-row td { border: 1px solid #ccc; padding: 5px 8px; font-size: 10px; }
  .grand-total { background: #F4EBDE !important; color: #111; font-weight: bold; font-size: 12px; }
  .computer-note { text-align: center; font-size: 9px; color: #555; padding: 4px; border-top: 1px solid #eee; }
  .logo-circle { width: 48px; height: 48px; border-radius: 50%; border: 2px solid #b8860b; display: flex; align-items: center; justify-content: center; font-weight: bold; font-size: 18px; color: #b8860b; margin-right: 8px; }
</style>
$htmlContent
</div>
''';

  try {
    final response = await http.post(
      Uri.parse('${ApiService.baseUrl}/generate-pdf'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'html': wrappedHtml,
        'filename': '$title.pdf',
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final pdfUrl = (data['s3Url'] ?? data['url']) as String?;
      final base64Pdf = data['base64'] as String?;

      scaffoldMessenger.hideCurrentSnackBar();

      // Decode PDF Bytes safely whether Base64 or Comma-separated uint8 array
      List<int>? pdfBytes;
      if (base64Pdf != null && base64Pdf.isNotEmpty) {
        if (base64Pdf.contains(',')) {
          pdfBytes = base64Pdf
              .split(',')
              .map((s) => int.tryParse(s.trim()))
              .whereType<int>()
              .toList();
        } else {
          try {
            pdfBytes = base64Decode(base64Pdf);
          } catch (_) {}
        }
      }

      final docUrl = ((data['url'] as String?)?.isNotEmpty == true
              ? data['url']
              : data['s3Url']) as String? ??
          '';

      if (mode == 'download') {
        // Only download PDF file directly to local PC
        _triggerLocalPdfDownload(pdfBytes, pdfUrl, title);
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 10),
                Text('PDF downloaded to PC successfully!'),
              ],
            ),
            backgroundColor: Colors.green.shade700,
            duration: const Duration(seconds: 4),
          ),
        );
      } else if (mode == 'whatsapp') {
        final msg = '''
*TECHNO HANDS*
📄 *$title*
👉 $docUrl

_Thank you for your business!_'''.trim();
        final waUrl = 'https://api.whatsapp.com/send?text=${Uri.encodeComponent(msg)}';

        // Reliable anchor click to bypass browser popup blockers
        final anchor = html.AnchorElement(href: waUrl)
          ..target = '_blank'
          ..rel = 'noopener noreferrer'
          ..style.display = 'none';
        html.document.body?.append(anchor);
        anchor.click();
        anchor.remove();

        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 10),
                Text('Opening WhatsApp...'),
              ],
            ),
            action: SnackBarAction(
              label: 'Open WhatsApp',
              textColor: Colors.yellow,
              onPressed: () {
                html.window.open(waUrl, '_blank');
              },
            ),
            backgroundColor: const Color(0xFF25D366),
            duration: const Duration(seconds: 8),
          ),
        );
      } else if (mode == 'email') {
        // Open Direct Nodemailer Email Dialog with attached PDF
        if (context.mounted) {
          _showSendEmailDialog(
            context: context,
            title: title,
            pdfUrl: pdfUrl ?? docUrl,
            base64Pdf: base64Pdf,
            defaultEmail: recipientEmail,
          );
        }
      }
      return;
    }

    throw Exception('Server returned ${response.statusCode}: ${response.body}');
  } catch (e) {
    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Text('Failed to generate PDF: $e'),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 5),
      ),
    );
  }
}

/// Direct mailto: Email Dialog with pre-filled Document Link & Title
void _showSendEmailDialog({
  required BuildContext context,
  required String title,
  required String pdfUrl,
  String? base64Pdf,
  String? defaultEmail,
}) {
  final emailController = TextEditingController(text: defaultEmail ?? '');

  showDialog(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.email_rounded, color: Color(0xFF3498DB), size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Email $title',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Send document details and PDF download link via Gmail:',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Recipient Email Address (Optional)',
                  hintText: 'e.g. client@company.com',
                  prefixIcon: const Icon(Icons.alternate_email, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFF0A2F59), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$title (PDF link included in email)',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0A2F59)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A2F59),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final email = emailController.text.trim();
              final messenger = ScaffoldMessenger.of(context);
              Navigator.of(dialogContext).pop();

              final bodyText = '''
Dear Sir/Madam,

Please find the document details below:

Document: $title
${pdfUrl.isNotEmpty ? 'View/Download PDF: $pdfUrl\n' : ''}
Thank you,
TECHNO HANDS'''.trim();

              // Official Gmail Web Compose URL (opens Gmail directly without blank page)
              final gmailUrl = 'https://mail.google.com/mail/?view=cm&fs=1'
                  '&to=${Uri.encodeComponent(email)}'
                  '&su=${Uri.encodeComponent(title)}'
                  '&body=${Uri.encodeComponent(bodyText)}';

              html.window.open(gmailUrl, '_blank');

              messenger.showSnackBar(
                const SnackBar(
                  content: Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.white),
                      SizedBox(width: 10),
                      Text('Opening Gmail composer...'),
                    ],
                  ),
                  backgroundColor: Color(0xFF0A2F59),
                  duration: Duration(seconds: 4),
                ),
              );
            },
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Open in Gmail'),
          ),
        ],
      );
    },
  );
}

void _triggerLocalPdfDownload(List<int>? pdfBytes, String? pdfUrl, String title) {
  final cleanName = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').replaceAll(RegExp(r'\s+'), '_');
  final filename = cleanName.toLowerCase().endsWith('.pdf') ? cleanName : '$cleanName.pdf';

  if (pdfBytes != null && pdfBytes.isNotEmpty) {
    final blob = html.Blob([pdfBytes], 'application/pdf');
    final blobUrl = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: blobUrl)
      ..setAttribute('download', filename)
      ..style.display = 'none';
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(blobUrl);
  } else if (pdfUrl != null && pdfUrl.isNotEmpty) {
    final anchor = html.AnchorElement(href: pdfUrl)
      ..setAttribute('download', filename)
      ..setAttribute('target', '_blank')
      ..style.display = 'none';
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
  }
}
