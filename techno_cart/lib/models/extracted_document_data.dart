class ExtractedItem {
  final String description;
  final String hsn;
  final String materialRequired;
  final String hrcRequirement;
  final double quantity;
  final String unit;
  final double rate;
  final double gstPercent;
  final double amount;
  final String shape;
  final String grade;
  final String size;
  final String radius;
  final String width;
  final String thickness;
  final int pieces;

  ExtractedItem({
    required this.description,
    this.hsn = '',
    this.materialRequired = '',
    this.hrcRequirement = '',
    this.quantity = 1,
    this.unit = 'Kgs',
    this.rate = 0,
    this.gstPercent = 18,
    this.amount = 0,
    this.shape = '',
    this.grade = '',
    this.size = '',
    this.radius = '',
    this.width = '',
    this.thickness = '',
    this.pieces = 0,
  });

  Map<String, dynamic> toJson() => {
        'description': description,
        'hsn': hsn,
        'materialRequired': materialRequired,
        'hrcRequirement': hrcRequirement,
        'quantity': quantity,
        'unit': unit,
        'rate': rate,
        'gstPercent': gstPercent,
        'amount': amount,
        'shape': shape,
        'grade': grade,
        'size': size,
        'radius': radius,
        'width': width,
        'thickness': thickness,
        'pieces': pieces,
      };
}

class ExtractedDocumentData {
  final String rawText;
  final String partyName;
  final String documentNumber;
  final String documentDate;
  final String deliveryOrDueDate;
  final String gstin;
  final String pan;
  final String mobile;
  final String contactPerson;
  final String dispatchMode;
  final double? subtotal;
  final double? taxAmount;
  final double? grandTotal;
  final String supplierAddress;
  final String udyamNo;
  final String paymentTerms;
  final double? loadingCharges;
  final double? testingCharges;
  final List<ExtractedItem> items;

  ExtractedDocumentData({
    this.rawText = '',
    this.partyName = '',
    this.documentNumber = '',
    this.documentDate = '',
    this.deliveryOrDueDate = '',
    this.gstin = '',
    this.pan = '',
    this.mobile = '',
    this.contactPerson = '',
    this.dispatchMode = '',
    this.supplierAddress = '',
    this.udyamNo = '',
    this.paymentTerms = '',
    this.loadingCharges,
    this.testingCharges,
    this.subtotal,
    this.taxAmount,
    this.grandTotal,
    this.items = const [],
  });

  factory ExtractedDocumentData.fromBackendJson(Map<String, dynamic> data) {
    final partyName = (data['supplierName'] ?? data['vendorName'] ?? data['sellerName'] ?? data['companyName'] ?? data['partyName'] ?? data['customerName'] ?? '').toString().trim();
    final gstin = (data['supplierGst'] ?? data['gstNo'] ?? data['gstin'] ?? data['vendorGst'] ?? data['gstNumber'] ?? '').toString().trim();
    final pan = (data['supplierPan'] ?? data['panNo'] ?? data['pan'] ?? data['panNumber'] ?? '').toString().trim();
    final supplierAddress = (data['supplierAddress'] ?? data['vendorAddress'] ?? data['address'] ?? '').toString().trim();
    final mobile = (data['supplierPhone'] ?? data['phone'] ?? data['mobile'] ?? data['contact'] ?? '').toString().trim();
    final udyamNo = (data['udyamRegNo'] ?? data['udyamNo'] ?? data['udyam'] ?? '').toString().trim();
    final documentNumber = (data['invoiceNo'] ?? data['poNo'] ?? data['orderNo'] ?? '').toString().trim();
    final documentDate = (data['date'] ?? data['invoiceDate'] ?? data['poDate'] ?? '').toString().trim();
    final paymentTerms = (data['paymentTerms'] ?? data['terms'] ?? '').toString().trim();

    double? loadingCharges = double.tryParse(data['loadingCharges']?.toString() ?? '');
    double? testingCharges = double.tryParse(data['testingCharges']?.toString() ?? '');
    double? grandTotal = double.tryParse(data['grandTotal']?.toString() ?? data['totalAmount']?.toString() ?? '');
    double? taxAmount = double.tryParse(data['taxAmount']?.toString() ?? data['totalTax']?.toString() ?? '');
    double? subtotal = double.tryParse(data['subtotal']?.toString() ?? data['basicTotal']?.toString() ?? '');

    final List<ExtractedItem> items = [];
    if (data['items'] != null && data['items'] is List) {
      for (final it in data['items']) {
        final desc = (it['name'] ?? it['itemName'] ?? it['description'] ?? '').toString().trim();
        if (desc.isEmpty) continue;
        final grade = (it['grade'] ?? it['materialRequired'] ?? it['material'] ?? '').toString().trim();
        final size = (it['size'] ?? '').toString().replaceAll('Ø', '').trim();
        final qty = double.tryParse(it['quantity']?.toString() ?? it['qty']?.toString() ?? '1') ?? 1.0;
        final rate = double.tryParse(it['rate']?.toString() ?? it['price']?.toString() ?? '0') ?? 0.0;
        final unit = (it['unit'] ?? 'Kgs').toString().trim();
        final hsn = (it['hsn'] ?? '').toString().trim();
        final gst = double.tryParse(it['gstPercent']?.toString() ?? it['gst']?.toString() ?? '18') ?? 18.0;
        final shape = (it['shape'] ?? '').toString().trim();
        final radius = (it['radius'] ?? '').toString().trim();
        final width = (it['width'] ?? '').toString().trim();
        final thickness = (it['thickness'] ?? '').toString().trim();
        final pieces = int.tryParse(it['nos']?.toString() ?? it['pieces']?.toString() ?? '0') ?? 0;
        final amount = double.tryParse(it['amount']?.toString() ?? '') ?? (qty * rate);

        items.add(ExtractedItem(
          description: desc,
          hsn: hsn,
          materialRequired: grade,
          grade: grade,
          size: size,
          shape: shape,
          radius: radius,
          width: width,
          thickness: thickness,
          pieces: pieces,
          quantity: qty,
          unit: unit,
          rate: rate,
          gstPercent: gst,
          amount: amount,
        ));
      }
    }

    return ExtractedDocumentData(
      partyName: partyName,
      documentNumber: documentNumber,
      documentDate: documentDate,
      gstin: gstin,
      pan: pan,
      mobile: mobile,
      supplierAddress: supplierAddress,
      udyamNo: udyamNo,
      paymentTerms: paymentTerms,
      loadingCharges: loadingCharges,
      testingCharges: testingCharges,
      grandTotal: grandTotal,
      taxAmount: taxAmount,
      subtotal: subtotal,
      items: items,
    );
  }

  bool get isEmpty =>
      partyName.isEmpty &&
      documentNumber.isEmpty &&
      documentDate.isEmpty &&
      items.isEmpty;

  bool get isNotEmpty => !isEmpty;
}
