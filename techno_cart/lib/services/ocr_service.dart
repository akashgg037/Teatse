import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrService {
  /// Extracts text from an image file path using Google ML Kit Text Recognition.
  static Future<String> extractTextFromImagePath(String imagePath) async {
    print('\n🖼️ [OCR_SERVICE] Starting on-device ML Kit OCR for: $imagePath (kIsWeb: $kIsWeb)');
    if (kIsWeb) {
      print('⚠️ [OCR_SERVICE] ML Kit OCR is skipped on Web.');
      return '';
    }
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final textRecognizer =
          TextRecognizer(script: TextRecognitionScript.latin);
      final RecognizedText recognizedText =
          await textRecognizer.processImage(inputImage);
      await textRecognizer.close();

      print('🖼️ [OCR_SERVICE] OCR Succeeded! Recognized blocks: ${recognizedText.blocks.length}, Text length: ${recognizedText.text.length}');
      if (recognizedText.text.length > 500) {
        print('🖼️ [OCR_SERVICE] OCR Text Preview (first 500 chars):\n${recognizedText.text.substring(0, 500)}...\n');
      } else {
        print('🖼️ [OCR_SERVICE] Full OCR Text:\n${recognizedText.text}\n');
      }
      return recognizedText.text;
    } catch (e, stack) {
      print('❌ [OCR_SERVICE] OCR extraction error: $e');
      print('❌ [OCR_SERVICE] StackTrace: $stack');
      return '';
    }
  }
}
