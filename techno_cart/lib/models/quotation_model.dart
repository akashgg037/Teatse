class QuotationItem {
  String description;
  String subDescription;
  String hsn;
  String material;
  String drawingNo;
  double qty;
  String unit;
  double rate;
  double discount;
  String discountType; // '%' or '₹'
  double gstPercent;
  double taxAmount;
  double amount;

  QuotationItem({
    required this.description,
    this.subDescription = '',
    this.hsn = '',
    this.material = '',
    this.drawingNo = '',
    this.qty = 1,
    this.unit = 'PCS',
    this.rate = 0,
    this.discount = 0,
    this.discountType = '%',
    this.gstPercent = 18,
    this.taxAmount = 0,
    this.amount = 0,
  });

  factory QuotationItem.fromJson(Map<String, dynamic> json) {
    return QuotationItem(
      description: json['description']?.toString() ?? '',
      subDescription: json['subDescription']?.toString() ?? '',
      hsn: json['hsn']?.toString() ?? '',
      material: json['material']?.toString() ?? '',
      drawingNo: json['drawingNo']?.toString() ?? '',
      qty: (json['qty'] as num?)?.toDouble() ?? 1,
      unit: json['unit']?.toString() ?? 'PCS',
      rate: (json['rate'] as num?)?.toDouble() ?? 0,
      discount: (json['discount'] as num?)?.toDouble() ?? 0,
      discountType: json['discountType']?.toString() ?? '%',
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
      'discount': discount,
      'discountType': discountType,
      'gstPercent': gstPercent,
      'taxAmount': taxAmount,
      'amount': amount,
    };
  }
}

class QuotationModel {
  final String? id;
  final String prefix;
  final int? number;
  final String quoteNo;
  final DateTime quoteDate;
  final DateTime? dueDate;
  final DateTime? validUntil;

  // Reference & Logistics
  final String? poNo;
  final String? ewayBillNo;
  final String? challanNo;
  final String? challanDate;
  final String? paymentTerms;

  // Party Details
  final String? partyId;
  final String partyName;
  final String? partyGst;
  final String? partyPan;
  final String? partyAddress;
  final String? partyMobile;
  final String? partyEmail;

  // Line items
  final List<QuotationItem> items;

  // Tax & Financials
  final double taxableAmount;
  final double subTotal;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double taxAmount;
  final bool isInterstate;
  final double additionalCharges;
  final double discountAmount;
  final double roundOff;
  final double totalAmount;
  final double balanceAmount;

  final String status;

  // Bank & Signatory snapshot
  final String? bankName;
  final String? bankAccountNo;
  final String? bankIfsc;
  final String? bankBranch;
  final String? bankHolderName;
  final String? signatureData;
  final String? signatoryName;

  final String? termsAndConditions;
  final String? notes;
  final String? createdBy;
  final DateTime? createdAt;

  QuotationModel({
    this.id,
    this.prefix = '',
    this.number,
    required this.quoteNo,
    required this.quoteDate,
    this.dueDate,
    this.validUntil,
    this.poNo,
    this.ewayBillNo,
    this.challanNo,
    this.challanDate,
    this.paymentTerms,
    this.partyId,
    required this.partyName,
    this.partyGst,
    this.partyPan,
    this.partyAddress,
    this.partyMobile,
    this.partyEmail,
    required this.items,
    this.taxableAmount = 0,
    this.subTotal = 0,
    this.cgstAmount = 0,
    this.sgstAmount = 0,
    this.igstAmount = 0,
    this.taxAmount = 0,
    this.isInterstate = false,
    this.additionalCharges = 0,
    this.discountAmount = 0,
    this.roundOff = 0,
    this.totalAmount = 0,
    this.balanceAmount = 0,
    this.status = 'Draft',
    this.bankName,
    this.bankAccountNo,
    this.bankIfsc,
    this.bankBranch,
    this.bankHolderName,
    this.signatureData,
    this.signatoryName,
    this.termsAndConditions,
    this.notes,
    this.createdBy,
    this.createdAt,
  });

  factory QuotationModel.fromJson(Map<String, dynamic> json) {
    return QuotationModel(
      id: json['_id']?.toString() ?? json['id']?.toString(),
      prefix: json['prefix']?.toString() ?? '',
      number: json['number'] != null ? (json['number'] as num).toInt() : null,
      quoteNo: json['quoteNo']?.toString() ?? '',
      quoteDate: json['quoteDate'] != null ? DateTime.tryParse(json['quoteDate'].toString()) ?? DateTime.now() : DateTime.now(),
      dueDate: json['dueDate'] != null ? DateTime.tryParse(json['dueDate'].toString()) : null,
      validUntil: json['validUntil'] != null ? DateTime.tryParse(json['validUntil'].toString()) : null,
      poNo: json['poNo']?.toString(),
      ewayBillNo: json['ewayBillNo']?.toString(),
      challanNo: json['challanNo']?.toString(),
      challanDate: json['challanDate']?.toString(),
      paymentTerms: json['paymentTerms']?.toString(),
      partyId: json['partyId']?.toString(),
      partyName: json['partyName']?.toString() ?? '',
      partyGst: json['partyGst']?.toString(),
      partyPan: json['partyPan']?.toString(),
      partyAddress: json['partyAddress']?.toString(),
      partyMobile: json['partyMobile']?.toString(),
      partyEmail: json['partyEmail']?.toString(),
      items: (json['items'] as List<dynamic>?)
              ?.map((i) => QuotationItem.fromJson(i as Map<String, dynamic>))
              .toList() ??
          [],
      taxableAmount: (json['taxableAmount'] as num?)?.toDouble() ?? 0,
      subTotal: (json['subTotal'] as num?)?.toDouble() ?? 0,
      cgstAmount: (json['cgstAmount'] as num?)?.toDouble() ?? 0,
      sgstAmount: (json['sgstAmount'] as num?)?.toDouble() ?? 0,
      igstAmount: (json['igstAmount'] as num?)?.toDouble() ?? 0,
      taxAmount: (json['taxAmount'] as num?)?.toDouble() ?? 0,
      isInterstate: json['isInterstate'] == true,
      additionalCharges: (json['additionalCharges'] as num?)?.toDouble() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
      roundOff: (json['roundOff'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      balanceAmount: (json['balanceAmount'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'Draft',
      bankName: json['bankName']?.toString(),
      bankAccountNo: json['bankAccountNo']?.toString(),
      bankIfsc: json['bankIfsc']?.toString(),
      bankBranch: json['bankBranch']?.toString(),
      bankHolderName: json['bankHolderName']?.toString(),
      signatureData: json['signatureData']?.toString(),
      signatoryName: json['signatoryName']?.toString(),
      termsAndConditions: json['termsAndConditions']?.toString(),
      notes: json['notes']?.toString(),
      createdBy: json['createdBy']?.toString(),
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': id,
      'prefix': prefix,
      if (number != null) 'number': number,
      'quoteNo': quoteNo,
      'quoteDate': quoteDate.toIso8601String(),
      if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
      if (validUntil != null) 'validUntil': validUntil!.toIso8601String(),
      if (poNo != null) 'poNo': poNo,
      if (ewayBillNo != null) 'ewayBillNo': ewayBillNo,
      if (challanNo != null) 'challanNo': challanNo,
      if (challanDate != null) 'challanDate': challanDate,
      if (paymentTerms != null) 'paymentTerms': paymentTerms,
      if (partyId != null) 'partyId': partyId,
      'partyName': partyName,
      if (partyGst != null) 'partyGst': partyGst,
      if (partyPan != null) 'partyPan': partyPan,
      if (partyAddress != null) 'partyAddress': partyAddress,
      if (partyMobile != null) 'partyMobile': partyMobile,
      if (partyEmail != null) 'partyEmail': partyEmail,
      'items': items.map((i) => i.toJson()).toList(),
      'taxableAmount': taxableAmount,
      'subTotal': subTotal,
      'cgstAmount': cgstAmount,
      'sgstAmount': sgstAmount,
      'igstAmount': igstAmount,
      'taxAmount': taxAmount,
      'isInterstate': isInterstate,
      'additionalCharges': additionalCharges,
      'discountAmount': discountAmount,
      'roundOff': roundOff,
      'totalAmount': totalAmount,
      'balanceAmount': balanceAmount,
      'status': status,
      if (bankName != null) 'bankName': bankName,
      if (bankAccountNo != null) 'bankAccountNo': bankAccountNo,
      if (bankIfsc != null) 'bankIfsc': bankIfsc,
      if (bankBranch != null) 'bankBranch': bankBranch,
      if (bankHolderName != null) 'bankHolderName': bankHolderName,
      if (signatureData != null) 'signatureData': signatureData,
      if (signatoryName != null) 'signatoryName': signatoryName,
      if (termsAndConditions != null) 'termsAndConditions': termsAndConditions,
      if (notes != null) 'notes': notes,
      if (createdBy != null) 'createdBy': createdBy,
    };
  }
}
