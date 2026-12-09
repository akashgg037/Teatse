class MaterialIssueModel {
  final String id;
  final DateTime issueDate;
  final String productionOrderId;
  final String slipNumber;
  final String materialName;
  final String grade;
  final String size;
  final double issuedQty;
  final String unit;
  final String operatorName;

  const MaterialIssueModel({
    required this.id,
    required this.issueDate,
    required this.productionOrderId,
    required this.slipNumber,
    required this.materialName,
    required this.grade,
    required this.size,
    required this.issuedQty,
    required this.unit,
    required this.operatorName,
  });

  factory MaterialIssueModel.fromMap(Map<String, dynamic> map) {
    DateTime parsedDate;
    try {
      final rawDate = map['issueDate'] ?? map['issuedAt'] ?? map['createdAt'] ?? map['date'];
      if (rawDate is String) {
        parsedDate = DateTime.parse(rawDate);
      } else if (rawDate is int) {
        parsedDate = DateTime.fromMillisecondsSinceEpoch(rawDate);
      } else {
        parsedDate = DateTime.now();
      }
    } catch (_) {
      parsedDate = DateTime.now();
    }

    final rawQty = map['issuedQty'] ?? map['qty'] ?? map['quantity'] ?? map['issuedMaterialQty'];

    return MaterialIssueModel(
      id: map['_id']?.toString() ?? map['id']?.toString() ?? '',
      issueDate: parsedDate,
      productionOrderId: map['productionOrderId']?.toString() ?? map['orderId']?.toString() ?? map['productionOrder']?.toString() ?? 'N/A',
      slipNumber: map['slipNumber']?.toString() ?? map['slipNo']?.toString() ?? 'N/A',
      materialName: map['materialName']?.toString() ?? map['material']?.toString() ?? map['name']?.toString() ?? '',
      grade: map['grade']?.toString() ?? map['materialGrade']?.toString() ?? 'N/A',
      size: map['size']?.toString() ?? map['materialSize']?.toString() ?? 'N/A',
      issuedQty: rawQty != null ? (double.tryParse(rawQty.toString()) ?? 0.0) : 0.0,
      unit: map['unit']?.toString() ?? map['issueUnit']?.toString() ?? 'Kgs',
      operatorName: map['operatorName']?.toString() ?? map['operator']?.toString() ?? map['operatorId']?.toString() ?? 'N/A',
    );
  }
}
