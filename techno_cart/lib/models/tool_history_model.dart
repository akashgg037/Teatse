class ToolHistoryModel {
  final String id;
  final String toolId;
  final String toolCode;
  final String action;
  final String operatorId;
  final String orderId;
  final String notes;
  final DateTime createdAt;

  const ToolHistoryModel({
    required this.id,
    required this.toolId,
    required this.toolCode,
    required this.action,
    required this.operatorId,
    required this.orderId,
    this.notes = '',
    required this.createdAt,
  });

  factory ToolHistoryModel.fromMap(Map<String, dynamic> m) => ToolHistoryModel(
        id: m['_id']?.toString() ?? '',
        toolId: m['toolId']?.toString() ?? '',
        toolCode: m['toolCode'] ?? '',
        action: m['action'] ?? '',
        operatorId: m['operatorId'] ?? '',
        orderId: m['orderId'] ?? '',
        notes: m['notes'] ?? '',
        createdAt: DateTime.tryParse(m['createdAt'] ?? '') ?? DateTime.now(),
      );
}
