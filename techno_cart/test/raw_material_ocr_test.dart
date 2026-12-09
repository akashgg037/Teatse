import 'package:flutter_test/flutter_test.dart';
import 'package:techno_cart/utils/raw_material_ocr.dart';

void main() {
  test('extracts bright bar details from invoice text', () {
    const text = '''Supplier: Super Metal Manufacturing Co.
Invoice No: INV-722850-2024
Date: 14/05/2024
BRIGHT BAR (722850)
SAE 1140 BRIGHT
8 Ø × 9 Nos
10.800 KGS
Rate: 216.00
HSN: 722850
Batch: BATCH-221
Heat: HT-221
MTC: MTC-1001''';

    final result = RawMaterialOcrParser.parseInvoiceText(text);

    expect(result.length, 1);
    expect(result.first.materialName, 'Bright Bar');
    expect(result.first.materialGrade, 'SAE 1140');
    expect(result.first.shape, 'Round');
    expect(result.first.diameter, '8 mm');
    expect(result.first.pieces, 9);
    expect(result.first.weight, '10.800 Kg');
    expect(result.first.unit, 'Kg');
    expect(result.first.hsnCode, '722850');
    expect(result.first.rate, 216.0);
  });

  test('extracts multiple invoice item rows from OCR text', () {
    const text = '''Supplier: Super Metal Manufacturing Co.
Invoice No: INV-722850-2024
Date: 14/05/2024
BRIGHT BAR (722850) KGS 10.800 KGS 216.00 2,332.80
BRIGHT BAR (722850) KGS 38.400 KGS 180.00 6,912.00
ALLOY STEEL BAR (722830) KGS 74.900 KGS 128.00 9,587.20''';

    final results = RawMaterialOcrParser.parseInvoiceText(text);

    expect(results.length, 3);
    expect(results[0].materialName, contains('Bright Bar'));
    expect(results[1].materialName, contains('Bright Bar'));
    expect(results[2].materialName, contains('Alloy Steel Bar'));
  });
}
