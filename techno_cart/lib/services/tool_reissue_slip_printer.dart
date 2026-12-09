import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order_model.dart';
import '../models/item_requirement_model.dart';

class ToolReissueSlipPrinter {
  static Future<void> printSlip({
    required OrderModel order,
    required OrderItemModel item,
    required ToolBreakageRequest request,
    required String issuedBy,
    required String slipNo,
    required String dateStr,
    String? issueNotes,
    int? remainingStock,
  }) async {
    try {
      final doc = pw.Document();

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1.5),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              padding: const pw.EdgeInsets.all(24),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Company & Slip Header
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'TECHNO HANDS ERP SYSTEM',
                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.blueGrey900,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'TOOL REISSUE & REPLACEMENT SLIP',
                            style: pw.TextStyle(
                              fontSize: 13,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.teal800,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'Slip No: $slipNo',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.green50,
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                          border: pw.Border.all(color: PdfColors.green300),
                        ),
                        child: pw.Text(
                          'ISSUED & DECREASED',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.green800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 16),
                  pw.Divider(color: PdfColors.grey400, thickness: 1),
                  pw.SizedBox(height: 14),

                  // Order Context Table
                  pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                      border: pw.Border.all(color: PdfColors.grey300),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Row(
                          children: [
                            pw.Expanded(child: _buildPdfField('Order ID', order.orderId)),
                            pw.Expanded(child: _buildPdfField('Customer', order.customerName)),
                            pw.Expanded(child: _buildPdfField('Date & Time', dateStr)),
                          ],
                        ),
                        pw.SizedBox(height: 10),
                        pw.Row(
                          children: [
                            pw.Expanded(child: _buildPdfField('Component / Item', item.name)),
                            pw.Expanded(child: _buildPdfField('Setup Stage', 'Setup ${request.setupNumber}')),
                            pw.Expanded(child: _buildPdfField('Machine', request.machineName ?? 'N/A')),
                          ],
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 16),

                  // Tool Details Box
                  pw.Container(
                    padding: const pw.EdgeInsets.all(14),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.amber50,
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                      border: pw.Border.all(color: PdfColors.amber300),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Row(
                              children: [
                                pw.Container(
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: const pw.BoxDecoration(
                                    color: PdfColors.amber700,
                                    borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                                  ),
                                  child: pw.Text(
                                    request.toolCode,
                                    style: pw.TextStyle(
                                      fontSize: 11,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColors.white,
                                    ),
                                  ),
                                ),
                                pw.SizedBox(width: 8),
                                pw.Text(
                                  request.toolName,
                                  style: pw.TextStyle(
                                    fontSize: 13,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColors.brown900,
                                  ),
                                ),
                              ],
                            ),
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.white,
                                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                                border: pw.Border.all(color: PdfColors.amber600),
                              ),
                              child: pw.Text(
                                'Reissued Qty: ${request.quantity} Nos',
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.brown800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 10),
                        pw.Divider(color: PdfColors.amber200, thickness: 0.8),
                        pw.SizedBox(height: 8),
                        pw.Row(
                          children: [
                            pw.Expanded(child: _buildPdfField('Breakage Reason', request.reason)),
                            pw.Expanded(child: _buildPdfField('Requested By', request.operatorName ?? 'Operator')),
                            pw.Expanded(child: _buildPdfField('Dispensed By', issuedBy)),
                          ],
                        ),
                        if (issueNotes != null && issueNotes.isNotEmpty) ...[
                          pw.SizedBox(height: 8),
                          _buildPdfField('Tool Crib Notes', issueNotes),
                        ],
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 14),

                  // Stock note
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.green50,
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                      border: pw.Border.all(color: PdfColors.green200),
                    ),
                    child: pw.Text(
                      remainingStock != null
                          ? 'Tool Master Inventory: Decreased by ${request.quantity}. (Remaining in Stock: $remainingStock)'
                          : 'Tool Master Inventory: Stock quantity decreased by ${request.quantity} and logged in Tool History.',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green900,
                      ),
                    ),
                  ),
                  pw.Spacer(),

                  // Signatures
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Container(width: 160, height: 1, color: PdfColors.grey600),
                          pw.SizedBox(height: 5),
                          pw.Text(
                            'Operator: ${request.operatorName ?? 'Operator'}',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                          pw.Text('(Receiver Signature)', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                        ],
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Container(width: 160, height: 1, color: PdfColors.grey600),
                          pw.SizedBox(height: 5),
                          pw.Text(
                            'Authorized By: $issuedBy',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey800,
                            ),
                          ),
                          pw.Text('(Store In-charge Signature)', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      );

      await Printing.layoutPdf(
        name: 'Tool_Reissue_Slip_${order.orderId}_${request.toolCode}',
        onLayout: (PdfPageFormat format) async => doc.save(),
      );
    } catch (e) {
      debugPrint('Error printing tool reissue slip: $e');
      rethrow;
    }
  }

  static pw.Widget _buildPdfField(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label.toUpperCase(),
          style: pw.TextStyle(
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey700,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.black,
          ),
        ),
      ],
    );
  }
}
