import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class PdfTextExtractorService {
  /// Extracts all selectable text in-memory from a PDF's bytes.
  static Future<String> extractText(Uint8List pdfBytes) async {
    print('\n📄 [PDF_EXTRACTOR] Starting in-memory text extraction (${pdfBytes.length} bytes)...');
    try {
      final PdfDocument document = PdfDocument(inputBytes: pdfBytes);
      final int pageCount = document.pages.count;
      print('📄 [PDF_EXTRACTOR] PDF loaded successfully! Total Pages: $pageCount');

      final PdfTextExtractor extractor = PdfTextExtractor(document);
      final String text = extractor.extractText();
      document.dispose();

      print('📄 [PDF_EXTRACTOR] Extraction complete! Extracted character count: ${text.length}');
      if (text.length > 500) {
        print('📄 [PDF_EXTRACTOR] Text Preview (first 500 chars):\n${text.substring(0, 500)}...\n');
      } else {
        print('📄 [PDF_EXTRACTOR] Full Extracted Text:\n$text\n');
      }
      return text;
    } catch (e, stack) {
      print('❌ [PDF_EXTRACTOR] Error extracting PDF text: $e');
      print('❌ [PDF_EXTRACTOR] StackTrace: $stack');
      return '';
    }
  }
}
