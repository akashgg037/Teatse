class CreditNoteItem {
  String description;
  String subDescription;
  String hsn;
  String material;
  String drawingNo;
  double qty;
  String unit;
  double rate;
  double discPercent;
  double gstPercent;
  double taxAmount;
  double amount;

  CreditNoteItem({
    required this.description,
    this.subDescription = '',
    this.hsn = '',
    this.material = '',
    this.drawingNo = '',
    this.qty = 1,
    this.unit = 'PCS',
    this.rate = 0,
    this.discPercent = 0,
    this.gstPercent = 18,
    this.taxAmount = 0,
    this.amount = 0,
  });

  double get netRate => rate * (1 - discPercent / 100);
  double get taxableValue => qty * netRate;

  factory CreditNoteItem.fromJson(Map<String, dynamic> json) {
    return CreditNoteItem(
      description: json['description']?.toString() ?? '',
      subDescription: json['subDescription']?.toString() ?? '',
      hsn: json['hsn']?.toString() ?? '',
      material: json['material']?.toString() ?? '',
      drawingNo: json['drawingNo']?.toString() ?? '',
      qty: (json['qty'] as num?)?.toDouble() ?? 0,
      unit: json['unit']?.toString() ?? 'PCS',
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
      'subDescription': subDescription,
      'hsn': hsn,
      'material': material,
      'drawingNo': drawingNo,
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

class CreditNoteModel {
  final String? id;
  final String creditNoteNo;
  final DateTime creditNoteDate;
  final String? originalInvoiceNo;
  final DateTime? originalInvoiceDate;
  final String? partyId;
  final String partyName;
  final String? partyGst;
  final String? partyPan;
  final String? partyAddress;
  final String? shippingAddress;
  final String? placeOfSupply;
  final String? partyMobile;
  final String? partyEmail;
  final List<CreditNoteItem> items;
  final double subTotal;
  final double discountAmount;
  final double taxAmount;
  final double additionalCharges;
  final double roundOff;
  final double totalAmount;
  final DateTime? dueDate;
  final String? poNo;
  final DateTime? poDate;
  final String? quoteNo;
  final String? paymentTerms;
  final String? termsAndConditions;
  final double advanceAmount;
  final double balanceDue;
  final String status;
  final String? bankName;
  final String? bankAccountNo;
  final String? bankIfsc;
  final String? bankBranch;
  final String? notes;
  final String? signatureData;
  final String? signatoryName;
  final String? signatoryTitle;
  final String? createdBy;
  final DateTime? createdAt;

  CreditNoteModel({
    this.id,
    required this.creditNoteNo,
    required this.creditNoteDate,
    this.originalInvoiceNo,
    this.originalInvoiceDate,
    this.partyId,
    required this.partyName,
    this.partyGst,
    this.partyPan,
    this.partyAddress,
    this.shippingAddress,
    this.placeOfSupply,
    this.partyMobile,
    this.partyEmail,
    required this.items,
    this.subTotal = 0,
    this.discountAmount = 0,
    this.taxAmount = 0,
    this.additionalCharges = 0,
    this.roundOff = 0,
    this.totalAmount = 0,
    this.dueDate,
    this.poNo,
    this.poDate,
    this.quoteNo,
    this.paymentTerms,
    this.termsAndConditions,
    this.advanceAmount = 0,
    this.balanceDue = 0,
    this.status = 'Draft',
    this.bankName,
    this.bankAccountNo,
    this.bankIfsc,
    this.bankBranch,
    this.notes,
    this.signatureData,
    this.signatoryName,
    this.signatoryTitle,
    this.createdBy,
    this.createdAt,
  });

  factory CreditNoteModel.fromJson(Map<String, dynamic> json) {
    return CreditNoteModel(
      id: json['_id']?.toString() ?? json['id']?.toString(),
      creditNoteNo: json['creditNoteNo']?.toString() ?? '',
      creditNoteDate: json['creditNoteDate'] != null ? DateTime.tryParse(json['creditNoteDate'].toString()) ?? DateTime.now() : DateTime.now(),
      originalInvoiceNo: json['originalInvoiceNo']?.toString(),
      originalInvoiceDate: json['originalInvoiceDate'] != null ? DateTime.tryParse(json['originalInvoiceDate'].toString()) : null,
      partyId: json['partyId']?.toString(),
      partyName: json['partyName']?.toString() ?? '',
      partyGst: json['partyGst']?.toString(),
      partyPan: json['partyPan']?.toString(),
      partyAddress: json['partyAddress']?.toString(),
      shippingAddress: json['shippingAddress']?.toString(),
      placeOfSupply: json['placeOfSupply']?.toString(),
      partyMobile: json['partyMobile']?.toString(),
      partyEmail: json['partyEmail']?.toString(),
      items: (json['items'] as List<dynamic>?)
              ?.map((i) => CreditNoteItem.fromJson(i as Map<String, dynamic>))
              .toList() ??
          [],
      subTotal: (json['subTotal'] as num?)?.toDouble() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
      taxAmount: (json['taxAmount'] as num?)?.toDouble() ?? 0,
      additionalCharges: (json['additionalCharges'] as num?)?.toDouble() ?? 0,
      roundOff: (json['roundOff'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      dueDate: json['dueDate'] != null ? DateTime.tryParse(json['dueDate'].toString()) : null,
      poNo: json['poNo']?.toString(),
      poDate: json['poDate'] != null ? DateTime.tryParse(json['poDate'].toString()) : null,
      quoteNo: json['quoteNo']?.toString(),
      paymentTerms: json['paymentTerms']?.toString(),
      termsAndConditions: json['termsAndConditions']?.toString(),
      advanceAmount: (json['advanceAmount'] as num?)?.toDouble() ?? 0,
      balanceDue: (json['balanceDue'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'Draft',
      bankName: json['bankName']?.toString(),
      bankAccountNo: json['bankAccountNo']?.toString(),
      bankIfsc: json['bankIfsc']?.toString(),
      bankBranch: json['bankBranch']?.toString(),
      notes: json['notes']?.toString(),
      signatureData: json['signatureData']?.toString(),
      signatoryName: json['signatoryName']?.toString(),
      signatoryTitle: json['signatoryTitle']?.toString(),
      createdBy: json['createdBy']?.toString(),
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': id,
      'creditNoteNo': creditNoteNo,
      'creditNoteDate': creditNoteDate.toIso8601String(),
      if (originalInvoiceNo != null) 'originalInvoiceNo': originalInvoiceNo,
      if (originalInvoiceDate != null) 'originalInvoiceDate': originalInvoiceDate!.toIso8601String(),
      if (partyId != null) 'partyId': partyId,
      'partyName': partyName,
      if (partyGst != null) 'partyGst': partyGst,
      if (partyPan != null) 'partyPan': partyPan,
      if (partyAddress != null) 'partyAddress': partyAddress,
      if (shippingAddress != null) 'shippingAddress': shippingAddress,
      if (placeOfSupply != null) 'placeOfSupply': placeOfSupply,
      if (partyMobile != null) 'partyMobile': partyMobile,
      if (partyEmail != null) 'partyEmail': partyEmail,
      'items': items.map((i) => i.toJson()).toList(),
      'subTotal': subTotal,
      'discountAmount': discountAmount,
      'taxAmount': taxAmount,
      'additionalCharges': additionalCharges,
      'roundOff': roundOff,
      'totalAmount': totalAmount,
      if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
      if (poNo != null) 'poNo': poNo,
      if (poDate != null) 'poDate': poDate!.toIso8601String(),
      if (quoteNo != null) 'quoteNo': quoteNo,
      if (paymentTerms != null) 'paymentTerms': paymentTerms,
      if (termsAndConditions != null) 'termsAndConditions': termsAndConditions,
      'advanceAmount': advanceAmount,
      'balanceDue': balanceDue,
      'status': status,
      if (bankName != null) 'bankName': bankName,
      if (bankAccountNo != null) 'bankAccountNo': bankAccountNo,
      if (bankIfsc != null) 'bankIfsc': bankIfsc,
      if (bankBranch != null) 'bankBranch': bankBranch,
      if (notes != null) 'notes': notes,
      if (signatureData != null) 'signatureData': signatureData,
      if (signatoryName != null) 'signatoryName': signatoryName,
      if (signatoryTitle != null) 'signatoryTitle': signatoryTitle,
      if (createdBy != null) 'createdBy': createdBy,
    };
  }
}
