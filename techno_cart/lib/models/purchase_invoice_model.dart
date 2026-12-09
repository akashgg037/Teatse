class PurchaseItem {
  String description;
  String hsn;
  String material; // Grade
  String drawingNo; // Size/Dimension
  String shape;    // Round / Flat
  String radius;
  String width;
  String thickness;
  String size;
  int pieces;
  double feet;
  double meter;
  double qty;
  String unit;
  double rate;
  double discPercent;
  double gstPercent;
  double taxAmount;
  double amount;

  PurchaseItem({
    required this.description,
    this.hsn = '',
    this.material = '',
    this.drawingNo = '',
    this.shape = '',
    this.radius = '',
    this.width = '',
    this.thickness = '',
    this.size = '',
    this.pieces = 0,
    this.feet = 0,
    this.meter = 0,
    this.qty = 1,
    this.unit = 'Kgs',
    this.rate = 0,
    this.discPercent = 0,
    this.gstPercent = 18,
    this.taxAmount = 0,
    this.amount = 0,
  });

  double get netRate => rate * (1 - discPercent / 100);
  double get taxableValue => qty * netRate;

  factory PurchaseItem.fromJson(Map<String, dynamic> json) {
    return PurchaseItem(
      description: json['description']?.toString() ?? '',
      hsn: json['hsn']?.toString() ?? '',
      material: json['material']?.toString() ?? '',
      drawingNo: json['drawingNo']?.toString() ?? '',
      shape: json['shape']?.toString() ?? '',
      radius: json['radius']?.toString() ?? '',
      width: json['width']?.toString() ?? '',
      thickness: json['thickness']?.toString() ?? '',
      size: json['size']?.toString() ?? '',
      pieces: (json['pieces'] as num?)?.toInt() ?? 0,
      feet: (json['feet'] as num?)?.toDouble() ?? 0,
      meter: (json['meter'] as num?)?.toDouble() ?? 0,
      qty: (json['qty'] as num?)?.toDouble() ?? 0,
      unit: json['unit']?.toString() ?? 'Kgs',
      rate: (json['rate'] as num?)?.toDouble() ?? 0,
      discPercent: (json['discPercent'] as num?)?.toDouble() ?? 0,
      gstPercent: (json['gstPercent'] as num?)?.toDouble() ?? 18,
      taxAmount: (json['taxAmount'] as num?)?.toDouble() ?? 0,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'description': description,
      'hsn': hsn,
      'material': material,
      'drawingNo': drawingNo,
      'shape': shape,
      'radius': radius,
      'width': width,
      'thickness': thickness,
      'size': size,
      'pieces': pieces,
      'feet': feet,
      'meter': meter,
      'qty': qty,
      'unit': unit,
      'rate': rate,
      'discPercent': discPercent,
      'gstPercent': gstPercent,
      'taxAmount': taxAmount,
      'amount': amount,
    };
  }
}

class PurchaseInvoiceModel {
  final String? id;
  final String invoiceNo;
  final String? poId;
  final String? supplierInvoiceNo;
  final String? partyId;
  final String partyName;
  final String? partyGst;
  final String? partyPan;
  final String? partyAddress;
  final String? shippingAddress;
  final String? placeOfSupply;
  final String? partyMobile;
  final String? partyEmail;
  final String? partyUdyam;
  final String? poNo;
  final DateTime? poDate;
  final DateTime invoiceDate;
  final DateTime? dueDate;
  final List<PurchaseItem> items;
  final double subTotal;
  final double discountAmount;
  final double taxAmount;
  final double additionalCharges;
  final double loadingCharges;
  final double testingCharges;
  final double igstPercent;
  final double igstAmount;
  final double roundOff;
  final double totalAmount;
  final double advanceAmount;
  final double balanceDue;
  final String status;
  final String? bankName;
  final String? bankAccountNo;
  final String? bankIfsc;
  final String? bankBranch;
  final String? paymentTerms;
  final String? termsAndConditions;
  final String? notes;
  final String? signatureData;
  final String? signatoryName;
  final String? signatoryTitle;
  final String? createdBy;
  final DateTime? createdAt;
  final String? supplierInvoiceFile;

  PurchaseInvoiceModel({
    this.id,
    required this.invoiceNo,
    this.poId,
    this.supplierInvoiceNo,
    this.partyId,
    required this.partyName,
    this.partyGst,
    this.partyPan,
    this.partyAddress,
    this.shippingAddress,
    this.placeOfSupply,
    this.partyMobile,
    this.partyEmail,
    this.partyUdyam,
    this.poNo,
    this.poDate,
    required this.invoiceDate,
    this.dueDate,
    required this.items,
    this.subTotal = 0,
    this.discountAmount = 0,
    this.taxAmount = 0,
    this.additionalCharges = 0,
    this.loadingCharges = 0,
    this.testingCharges = 0,
    this.igstPercent = 0,
    this.igstAmount = 0,
    this.roundOff = 0,
    this.totalAmount = 0,
    this.advanceAmount = 0,
    this.balanceDue = 0,
    this.status = 'Draft',
    this.bankName,
    this.bankAccountNo,
    this.bankIfsc,
    this.bankBranch,
    this.paymentTerms,
    this.termsAndConditions,
    this.notes,
    this.signatureData,
    this.signatoryName,
    this.signatoryTitle,
    this.createdBy,
    this.createdAt,
    this.supplierInvoiceFile,
  });

  factory PurchaseInvoiceModel.fromJson(Map<String, dynamic> json) {
    return PurchaseInvoiceModel(
      id: json['_id']?.toString() ?? json['id']?.toString(),
      invoiceNo: json['invoiceNo']?.toString() ?? '',
      poId: json['poId']?.toString(),
      supplierInvoiceNo: json['supplierInvoiceNo']?.toString(),
      partyId: json['partyId']?.toString(),
      partyName: json['partyName']?.toString() ?? '',
      partyGst: json['partyGst']?.toString(),
      partyPan: json['partyPan']?.toString(),
      partyAddress: json['partyAddress']?.toString(),
      shippingAddress: json['shippingAddress']?.toString(),
      placeOfSupply: json['placeOfSupply']?.toString(),
      partyMobile: json['partyMobile']?.toString(),
      partyEmail: json['partyEmail']?.toString(),
      partyUdyam: json['partyUdyam']?.toString(),
      poNo: json['poNo']?.toString(),
      poDate: json['poDate'] != null ? DateTime.tryParse(json['poDate'].toString()) : null,
      invoiceDate: json['invoiceDate'] != null ? DateTime.tryParse(json['invoiceDate'].toString()) ?? DateTime.now() : DateTime.now(),
      dueDate: json['dueDate'] != null ? DateTime.tryParse(json['dueDate'].toString()) : null,
      items: (json['items'] as List<dynamic>?)
              ?.map((i) => PurchaseItem.fromJson(i as Map<String, dynamic>))
              .toList() ??
          [],
      subTotal: (json['subTotal'] as num?)?.toDouble() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
      taxAmount: (json['taxAmount'] as num?)?.toDouble() ?? 0,
      additionalCharges: (json['additionalCharges'] as num?)?.toDouble() ?? 0,
      loadingCharges: (json['loadingCharges'] as num?)?.toDouble() ?? 0,
      testingCharges: (json['testingCharges'] as num?)?.toDouble() ?? 0,
      igstPercent: (json['igstPercent'] as num?)?.toDouble() ?? 0,
      igstAmount: (json['igstAmount'] as num?)?.toDouble() ?? 0,
      roundOff: (json['roundOff'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      advanceAmount: (json['advanceAmount'] as num?)?.toDouble() ?? 0,
      balanceDue: (json['balanceDue'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'Draft',
      bankName: json['bankName']?.toString(),
      bankAccountNo: json['bankAccountNo']?.toString(),
      bankIfsc: json['bankIfsc']?.toString(),
      bankBranch: json['bankBranch']?.toString(),
      paymentTerms: json['paymentTerms']?.toString(),
      termsAndConditions: json['termsAndConditions']?.toString(),
      notes: json['notes']?.toString(),
      signatureData: json['signatureData']?.toString(),
      signatoryName: json['signatoryName']?.toString(),
      signatoryTitle: json['signatoryTitle']?.toString(),
      createdBy: json['createdBy']?.toString(),
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
      supplierInvoiceFile: json['supplierInvoiceFile']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': id,
      'invoiceNo': invoiceNo,
      if (poId != null) 'poId': poId,
      if (supplierInvoiceNo != null) 'supplierInvoiceNo': supplierInvoiceNo,
      if (partyId != null) 'partyId': partyId,
      'partyName': partyName,
      if (partyGst != null) 'partyGst': partyGst,
      if (partyPan != null) 'partyPan': partyPan,
      if (partyAddress != null) 'partyAddress': partyAddress,
      if (shippingAddress != null) 'shippingAddress': shippingAddress,
      if (placeOfSupply != null) 'placeOfSupply': placeOfSupply,
      if (partyMobile != null) 'partyMobile': partyMobile,
      if (partyEmail != null) 'partyEmail': partyEmail,
      'partyUdyam': partyUdyam,
      if (poNo != null) 'poNo': poNo,
      if (poDate != null) 'poDate': poDate!.toIso8601String(),
      'invoiceDate': invoiceDate.toIso8601String(),
      if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
      'items': items.map((i) => i.toJson()).toList(),
      'subTotal': subTotal,
      'discountAmount': discountAmount,
      'taxAmount': taxAmount,
      'additionalCharges': additionalCharges,
      'loadingCharges': loadingCharges,
      'testingCharges': testingCharges,
      'igstPercent': igstPercent,
      'igstAmount': igstAmount,
      'roundOff': roundOff,
      'totalAmount': totalAmount,
      'advanceAmount': advanceAmount,
      'balanceDue': balanceDue,
      'status': status,
      if (bankName != null) 'bankName': bankName,
      if (bankAccountNo != null) 'bankAccountNo': bankAccountNo,
      if (bankIfsc != null) 'bankIfsc': bankIfsc,
      if (bankBranch != null) 'bankBranch': bankBranch,
      if (paymentTerms != null) 'paymentTerms': paymentTerms,
      if (termsAndConditions != null) 'termsAndConditions': termsAndConditions,
      if (notes != null) 'notes': notes,
      if (signatureData != null) 'signatureData': signatureData,
      if (signatoryName != null) 'signatoryName': signatoryName,
      if (signatoryTitle != null) 'signatoryTitle': signatoryTitle,
      if (createdBy != null) 'createdBy': createdBy,
      if (supplierInvoiceFile != null) 'supplierInvoiceFile': supplierInvoiceFile,
    };
  }
}
