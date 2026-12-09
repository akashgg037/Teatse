import 'package:flutter/material.dart';
import '../models/extracted_document_data.dart';
import '../services/document_extraction_service.dart';
import '../typography.dart';
import '../utils/file_picker_helper.dart';

class DocumentUploadExtractCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final Function(ExtractedDocumentData data) onExtracted;
  final Function(bool loading, String? message)? onLoadingChanged;

  const DocumentUploadExtractCard({
    super.key,
    this.title = 'AI Auto-Fill from Document',
    this.subtitle = 'Upload a PO/Invoice (PDF/Photo) to auto-fill fields',
    required this.onExtracted,
    this.onLoadingChanged,
  });

  @override
  State<DocumentUploadExtractCard> createState() =>
      _DocumentUploadExtractCardState();
}

class _DocumentUploadExtractCardState extends State<DocumentUploadExtractCard> {
  bool _isLoading = false;
  String? _statusMessage;
  String? _extractedFileName;
  int _extractedFieldsCount = 0;

  Future<void> _pickFile() async {
    print('\n🎴 [DOCUMENT_UPLOAD_CARD] User tapped "PDF / Photo" button');
    try {
      final fileData = await pickFileData();
      if (fileData != null) {
        final fileName = fileData['name'] ?? 'document.pdf';
        final base64Data = fileData['base64'] ?? '';

        if (base64Data.isEmpty) {
          _handleError('Selected file is empty or could not be read.');
          return;
        }

        print('🎴 [DOCUMENT_UPLOAD_CARD] Picked file: $fileName');
        setState(() {
          _isLoading = true;
          _extractedFileName = fileName;
          _statusMessage = 'Reading document and extracting fields...';
        });
        widget.onLoadingChanged?.call(true, 'Reading & Extracting Document...');

        // Allow UI frame to render the full-page loader overlay
        await Future.delayed(const Duration(milliseconds: 300));

        final data = await DocumentExtractionService.extractFromBase64(
            fileName, base64Data);

        // Keep loader visible briefly so user sees the progress clearly
        await Future.delayed(const Duration(milliseconds: 800));
        _handleExtractionResult(data);
      } else {
        print('⚠️ [DOCUMENT_UPLOAD_CARD] User cancelled file selection.');
      }
    } catch (e, stack) {
      print('❌ [DOCUMENT_UPLOAD_CARD] Exception in _pickFile: $e\n$stack');
      _handleError('Failed to read file: $e');
    }
  }

  void _handleExtractionResult(ExtractedDocumentData data) {
    int count = 0;
    if (data.partyName.isNotEmpty) count++;
    if (data.documentNumber.isNotEmpty) count++;
    if (data.documentDate.isNotEmpty) count++;
    if (data.deliveryOrDueDate.isNotEmpty) count++;
    if (data.gstin.isNotEmpty) count++;
    if (data.pan.isNotEmpty) count++;
    if (data.mobile.isNotEmpty) count++;
    if (data.contactPerson.isNotEmpty) count++;
    if (data.dispatchMode.isNotEmpty) count++;
    if (data.items.isNotEmpty) count += data.items.length;

    print('🎴 [DOCUMENT_UPLOAD_CARD] Extraction result count: $count. Invoking onExtracted callback...');

    widget.onLoadingChanged?.call(false, null);
    setState(() {
      _isLoading = false;
      _extractedFieldsCount = count;
      if (count > 0) {
        _statusMessage =
            'Successfully extracted $count fields & items! Form auto-populated.';
      } else {
        _statusMessage =
            'Document scanned, but could not detect standard fields. You can still fill the form manually.';
      }
    });

    widget.onExtracted(data);
  }

  void _handleError(String message) {
    print('❌ [DOCUMENT_UPLOAD_CARD] Handle error: $message');
    widget.onLoadingChanged?.call(false, null);
    setState(() {
      _isLoading = false;
      _statusMessage = message;
    });
  }

  void _clearState() {
    setState(() {
      _isLoading = false;
      _statusMessage = null;
      _extractedFileName = null;
      _extractedFieldsCount = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: pri.withOpacity(0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: pri.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.document_scanner_rounded,
                    color: pri, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: priText,
                      ),
                    ),
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: secText,
                      ),
                    ),
                  ],
                ),
              ),
              if (_extractedFileName != null && !_isLoading)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: secText,
                  onPressed: _clearState,
                  tooltip: 'Clear scan result',
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isLoading) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(pri),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _statusMessage ?? 'Scanning document...',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: pri,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_statusMessage != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _extractedFieldsCount > 0
                    ? pri.withOpacity(0.1)
                    : Colors.amber.withOpacity(0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(
                    _extractedFieldsCount > 0
                        ? Icons.check_circle_outline_rounded
                        : Icons.info_outline_rounded,
                    size: 16,
                    color: _extractedFieldsCount > 0 ? pri : Colors.orange[800],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _extractedFieldsCount > 0
                            ? pri
                            : Colors.orange[900],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _pickFile,
              icon: const Icon(Icons.upload_file_outlined,
                  size: 18, color: Colors.white),
              label: const Text(
                'Upload PDF / Photo',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: pri,
                elevation: 1.5,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
