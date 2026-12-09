import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;

/// Reliably opens a new window with the rendered HTML document and launches the browser's native print / save as PDF dialog.
void printHtmlDocument(String title, String htmlContent) {
  try {
    final fullHtml = '''
<!DOCTYPE html>
<html>
  <head>
    <meta charset="utf-8">
    <title>$title</title>
    <style>
      body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; margin: 30px; color: #111; }
      @media print {
        @page { margin: 12mm; size: auto; }
        body { margin: 0; }
      }
    </style>
  </head>
  <body>
    $htmlContent
    <script>
      window.onload = function() {
        window.focus();
        setTimeout(function() {
          window.print();
        }, 300);
      };
    </script>
  </body>
</html>
''';

    final blob = html.Blob([fullHtml], 'text/html');
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.window.open(url, '_blank');

    Future.delayed(const Duration(seconds: 15), () {
      html.Url.revokeObjectUrl(url);
    });
  } catch (e) {
    print('Print error: $e');
  }
}
