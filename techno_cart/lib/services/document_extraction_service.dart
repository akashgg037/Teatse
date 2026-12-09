import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import '../models/extracted_document_data.dart';
import 'document_field_parser.dart';
import 'ocr_service.dart';
import 'pdf_text_extractor.dart';

class DocumentExtractionService {
  /// Extracts data on mobile from filename and base64 string using local parsing (no backend AI).
  static Future<ExtractedDocumentData> extractFromBase64(
      String fileName, String base64Data) async {
    print('\n================ [DOCUMENT_EXTRACTION_SERVICE - LOCAL] ================');
    print('📂 [LOCAL_EXTRACTION] Extracting locally: $fileName');

    String extractedText = '';
    final fileExt = fileName.split('.').last.toLowerCase();

    try {
      String cleanBase64 = base64Data;
      if (cleanBase64.contains(',')) {
        cleanBase64 = cleanBase64.split(',').last;
      }
      final bytes = base64Decode(cleanBase64);

      if (fileExt == 'pdf') {
        print('📄 [LOCAL_EXTRACTION] Running local PDF text extraction...');
        extractedText = await PdfTextExtractorService.extractText(bytes);
      } else {
        print('🖼️ [LOCAL_EXTRACTION] Running local OCR...');
        if (!kIsWeb) {
          final tempDir = Directory.systemTemp;
          final tempFile = File('${tempDir.path}/temp_ocr_$fileName');
          await tempFile.writeAsBytes(bytes);
          extractedText = await OcrService.extractTextFromImagePath(tempFile.path);
          try {
            await tempFile.delete();
          } catch (_) {}
        }
      }
    } catch (e) {
      print('❌ [LOCAL_EXTRACTION] Error reading bytes for local extraction: $e');
    }

    print('📊 [LOCAL_EXTRACTION] Extracted raw text length: ${extractedText.length}');
    final parsedData = DocumentFieldParser.parse(extractedText);
    print('========================================================================\n');
    return parsedData;
  }

  /// Extracts data on-device from a picked PlatformFile (from file_picker).
  static Future<ExtractedDocumentData> extractFromPlatformFile(
      PlatformFile file) async {
    final fileName = file.name;
    final fileExt = fileName.split('.').last.toLowerCase();
    print('\n================ [DOCUMENT_EXTRACTION_SERVICE - LOCAL] ================');
    print('📂 [LOCAL_EXTRACTION] File picked: ${file.name}');
    print('📂 [LOCAL_EXTRACTION] Path: ${file.path}');

    String extractedText = '';

    if (fileExt == 'pdf') {
      print('📄 [LOCAL_EXTRACTION] Running local PDF extraction...');
      Uint8List? bytes;
      if (file.path != null && file.path!.isNotEmpty && !kIsWeb) {
        try {
          bytes = await File(file.path!).readAsBytes();
        } catch (e) {
          print('❌ [LOCAL_EXTRACTION] Error reading bytes: $e');
        }
      }
      if (bytes != null) {
        extractedText = await PdfTextExtractorService.extractText(bytes);
      }
    } else if (fileExt == 'png' ||
        fileExt == 'jpg' ||
        fileExt == 'jpeg' ||
        fileExt == 'webp') {
      print('🖼️ [LOCAL_EXTRACTION] Running local OCR...');
      if (file.path != null && file.path!.isNotEmpty && !kIsWeb) {
        extractedText = await OcrService.extractTextFromImagePath(file.path!);
      }
    }

    print('📊 [LOCAL_EXTRACTION] Extracted raw text length: ${extractedText.length}');
    final parsedData = DocumentFieldParser.parse(extractedText);
    print('========================================================================\n');
    return parsedData;
  }

  /// Extracts data on-device from a captured/picked XFile (from image_picker or camera).
  static Future<ExtractedDocumentData> extractFromXFile(XFile file) async {
    final fileName = file.name;
    final fileExt = fileName.split('.').last.toLowerCase();
    print('\n================ [DOCUMENT_EXTRACTION_SERVICE - LOCAL] ================');
    print('📸 [LOCAL_EXTRACTION] XFile picked: ${file.name}');

    String extractedText = '';

    if (fileExt == 'pdf') {
      try {
        final bytes = await file.readAsBytes();
        extractedText = await PdfTextExtractorService.extractText(bytes);
      } catch (e) {
        print('❌ [LOCAL_EXTRACTION] Error reading PDF bytes: $e');
      }
    } else {
      if (!kIsWeb && file.path.isNotEmpty) {
        extractedText = await OcrService.extractTextFromImagePath(file.path);
      }
    }

    print('📊 [LOCAL_EXTRACTION] Extracted raw text length: ${extractedText.length}');
    final parsedData = DocumentFieldParser.parse(extractedText);
    print('========================================================================\n');
    return parsedData;
  }

  /// Extracts data on-device from raw PDF bytes.
  static Future<ExtractedDocumentData> extractFromPdfBytes(
      Uint8List bytes) async {
    print('\n================ [DOCUMENT_EXTRACTION_SERVICE - LOCAL] ================');
    print('📄 [LOCAL_EXTRACTION] Extracting from PDF bytes (${bytes.length} bytes)...');
    final text = await PdfTextExtractorService.extractText(bytes);
    final parsedData = DocumentFieldParser.parse(text);
    print('========================================================================\n');
    return parsedData;
  }
}
