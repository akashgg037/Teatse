import 'package:flutter_test/flutter_test.dart';
import 'package:techno_cart/services/document_field_parser.dart';

void main() {
  group('DocumentFieldParser Tests', () {
    test('Correctly extracts from actual Signet Conductors PO PDF layout', () {
      const realPDFText = '''
SIGNET CONDUCTORS PRIVATE LIMITED
INDUSTRIAL MANUFACTURING DIVISION

Ref: SA/PO/2026-27/070
Date: 12-08-2026

M/s Techno Hands
Prem Nagar
Satna (M.P.) - 485001

Dear Sir,
We are pleased to place an order for the following industrial components for Project TH-26.

S.No.
Name
Material
Required
HRC
Required
Rate
(Rs.)
Quantity
(in Nos.)
Amount
(Rs.)

1
Hydraulic Cylinder Rod
EN19
32-36
2,850
25
71,250.00

2
Precision Guide Pin
C45
45-50
1,420
40
56,800.00

Sub Total: 1,28,050.00
Grand Total: 1,28,050.00
''';

      final data = DocumentFieldParser.parse(realPDFText);

      expect(data.partyName, equals('SIGNET CONDUCTORS PRIVATE LIMITED'));
      expect(data.documentNumber, equals('SA/PO/2026-27/070'));
      expect(data.documentDate, equals('2026-08-12'));
      expect(data.items.length, equals(2));

      expect(data.items[0].description, equals('Hydraulic Cylinder Rod'));
      expect(data.items[0].materialRequired, equals('EN19'));
      expect(data.items[0].hrcRequirement, equals('32-36'));
      expect(data.items[0].rate, equals(2850.0));
      expect(data.items[0].quantity, equals(25.0));
      expect(data.items[0].amount, equals(71250.0));

      expect(data.items[1].description, equals('Precision Guide Pin'));
      expect(data.items[1].materialRequired, equals('C45'));
      expect(data.items[1].hrcRequirement, equals('45-50'));
      expect(data.items[1].rate, equals(1420.0));
      expect(data.items[1].quantity, equals(40.0));
      expect(data.items[1].amount, equals(56800.0));
    });

    test('Correctly extracts PO Number, Date, GSTIN and Items from PO text', () {
      const samplePOText = '''
PURCHASE ORDER
M/s ACME Engineering Works Pvt Ltd
Plot 45, MIDC Bhosari, Pune

PO No: PO-2024-8891
PO Date: 15/08/2024
Delivery Date: 30/08/2024
GSTIN: 27AABCT3518Q1ZT
PAN No: AABCT3518Q
Contact Person: Rajesh Sharma
Mobile: 9876543210
Dispatch Mode: Road Transport

Item Description              HSN     Qty   Unit   Rate     Amount
1. CNC Shaft Machining Pin   8483    100   Nos    250.00   25000.00
2. MS Flange Plate D-120     7326     50   Nos    400.00   20000.00

Sub Total: Rs. 45000.00
Total GST: Rs. 8100.00
Grand Total: Rs. 53100.00
''';

      final data = DocumentFieldParser.parse(samplePOText);

      expect(data.documentNumber, equals('PO-2024-8891'));
      expect(data.documentDate, equals('2024-08-15'));
      expect(data.deliveryOrDueDate, equals('2024-08-30'));
      expect(data.gstin, equals('27AABCT3518Q1ZT'));
      expect(data.pan, equals('AABCT3518Q'));
      expect(data.mobile, equals('9876543210'));
      expect(data.contactPerson, equals('Rajesh Sharma'));
      expect(data.dispatchMode, equals('Road'));
      expect(data.subtotal, equals(45000.0));
      expect(data.taxAmount, equals(8100.0));
      expect(data.grandTotal, equals(53100.0));
      expect(data.items.length, greaterThanOrEqualTo(2));
      expect(data.items[0].description, contains('CNC Shaft Machining Pin'));
      expect(data.items[0].quantity, equals(100.0));
      expect(data.items[0].rate, equals(250.0));
    });

    test('Correctly extracts Vendor Tax Invoice details', () {
      const sampleInvoiceText = '''
TAX INVOICE
Supplier: Techno Steel Suppliers
GST No: 27ABCDE1234F1Z5
Invoice No: INV/24-25/1042
Invoice Date: 2024-09-02
Valid Till: 2024-09-15
Mobile: +91 9123456780

Description            HSN    Qty    Rate    Total
Mild Steel Round Bar  7208    500   75.00   37500.00

Grand Total: INR 44250.00
''';

      final data = DocumentFieldParser.parse(sampleInvoiceText);

      expect(data.partyName, equals('Techno Steel Suppliers'));
      expect(data.gstin, equals('27ABCDE1234F1Z5'));
      expect(data.documentNumber, equals('INV/24-25/1042'));
      expect(data.documentDate, equals('2024-09-02'));
      expect(data.deliveryOrDueDate, equals('2024-09-15'));
      expect(data.mobile, equals('9123456780'));
      expect(data.grandTotal, equals(44250.0));
    });

    test('Correctly extracts Super Metal Manufacturing Co raw material purchase invoice', () {
      const superMetalInvoice = '''
TAX INVOICE
SUPER METAL MANUFACTURING CO.
7, KIKA STREET MUMBAI 400 004
GSTIN: 27AABCS1234F1Z8
UDYAM REG NO: UD-27-1234567

Invoice No: 2971/2026-2027
Dated : 29-May-26
Mode/Terms of Payment : 100% AGAINST TAX INVOICE
Despatch through : Road Transport
Buyer: Techno Hands
Satna, Madhya Pradesh

1
ALLOY STEEL BAR [ 72284000 ]
EN 24
Flat 32 mm W x 16 mm Thk
54 [ Fifty - Four ] Nos Loose
604.000 KGS
145.00 KGS
87,580.00

LOADING , PACKING & FORWARDING CHARGES : 1,516.00
TESTING & ULTRASONIC CHARGES : 354.00
OUTPUT IGST 18% : 16,101.00
Grand Total : 1,05,551.00
''';

      final data = DocumentFieldParser.parse(superMetalInvoice);

      expect(data.partyName, contains('SUPER METAL'));
      expect(data.documentNumber, equals('2971/2026-2027'));
      expect(data.documentDate, equals('2026-05-29'));
      expect(data.paymentTerms, contains('100% AGAINST'));
      expect(data.loadingCharges, equals(1516.0));
      expect(data.testingCharges, equals(354.0));
      expect(data.taxAmount, equals(16101.0));
      expect(data.grandTotal, equals(105551.0));

      expect(data.items.length, equals(1));
      final item = data.items[0];
      expect(item.description, contains('ALLOY STEEL BAR'));
      expect(item.hsn, equals('72284000'));
      expect(item.grade, equals('EN 24'));
      expect(item.shape, equals('Flat'));
      expect(item.width, equals('32'));
      expect(item.thickness, equals('16'));
      expect(item.pieces, equals(54));
      expect(item.quantity, equals(604.0));
      expect(item.unit, equals('Kgs'));
      expect(item.rate, equals(145.0));
      expect(item.amount, equals(87580.0));
    });
  });
}
