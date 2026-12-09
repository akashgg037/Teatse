class DeliveryChallanItem {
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

  DeliveryChallanItem({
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

  factory DeliveryChallanItem.fromJson(Map<String, dynamic> json) {
    return DeliveryChallanItem(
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

class DeliveryChallanModel {
  final String? id;
  final String challanNo;
  final DateTime challanDate;
  final String? orderNo;
  final DateTime? orderDate;
  final String? poNo;
  final DateTime? poDate;

  final String? partyId;
  final String partyName;
  final String? partyGst;
  final String? partyPan;
  final String? partyAddress;
  final String? shippingAddress;
  final String? placeOfSupply;
  final String? partyMobile;
  final String? partyEmail;

  final List<DeliveryChallanItem> items;
  final double subTotal;
  final double discountAmount;
  final double taxAmount;
  final double additionalCharges;
  final double roundOff;
  final double totalAmount;

  final String status;
  final String? notes;
  final String? termsAndConditions;
  final String? signatureData;
  final String? signatoryName;
  final String? signatoryTitle;
  final String? createdBy;

  DeliveryChallanModel({
    this.id,
    required this.challanNo,
    required this.challanDate,
    this.orderNo,
    this.orderDate,
    this.poNo,
    this.poDate,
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
    this.status = 'Dispatched',
    this.notes,
    this.termsAndConditions,
    this.signatureData,
    this.signatoryName,
    this.signatoryTitle,
    this.createdBy,
  });

  factory DeliveryChallanModel.fromJson(Map<String, dynamic> json) {
    return DeliveryChallanModel(
      id: json['_id']?.toString() ?? json['id']?.toString(),
      challanNo: json['challanNo']?.toString() ?? '',
      challanDate: json['challanDate'] != null ? DateTime.tryParse(json['challanDate'].toString()) ?? DateTime.now() : DateTime.now(),
      orderNo: json['orderNo']?.toString(),
      orderDate: json['orderDate'] != null ? DateTime.tryParse(json['orderDate'].toString()) : null,
      poNo: json['poNo']?.toString(),
      poDate: json['poDate'] != null ? DateTime.tryParse(json['poDate'].toString()) : null,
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
              ?.map((item) => DeliveryChallanItem.fromJson(item as Map<String, dynamic>))
              .toList() ??
          [],
      subTotal: (json['subTotal'] as num?)?.toDouble() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
      taxAmount: (json['taxAmount'] as num?)?.toDouble() ?? 0,
      additionalCharges: (json['additionalCharges'] as num?)?.toDouble() ?? 0,
      roundOff: (json['roundOff'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'Dispatched',
      notes: json['notes']?.toString(),
      termsAndConditions: json['termsAndConditions']?.toString(),
      signatureData: json['signatureData']?.toString(),
      signatoryName: json['signatoryName']?.toString(),
      signatoryTitle: json['signatoryTitle']?.toString(),
      createdBy: json['createdBy']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': id,
      'challanNo': challanNo,
      'challanDate': challanDate.toIso8601String(),
      'orderNo': orderNo,
      'orderDate': orderDate?.toIso8601String(),
      'poNo': poNo,
      'poDate': poDate?.toIso8601String(),
      'partyId': partyId,
      'partyName': partyName,
      'partyGst': partyGst,
      'partyPan': partyPan,
      'partyAddress': partyAddress,
      'shippingAddress': shippingAddress,
      'placeOfSupply': placeOfSupply,
      'partyMobile': partyMobile,
      'partyEmail': partyEmail,
      'items': items.map((i) => i.toJson()).toList(),
      'subTotal': subTotal,
      'discountAmount': discountAmount,
      'taxAmount': taxAmount,
      'additionalCharges': additionalCharges,
      'roundOff': roundOff,
      'totalAmount': totalAmount,
      'status': status,
      'notes': notes,
      'termsAndConditions': termsAndConditions,
      'signatureData': signatureData,
      'signatoryName': signatoryName,
      'signatoryTitle': signatoryTitle,
      'createdBy': createdBy,
    };
  }
}
