class MachineHistoryModel {
  final String id;
  final String machineId;
  final String machineCode;
  final String machineName;
  final String action;
  final String operatorId;
  final String orderId;
  final String notes;
  final DateTime createdAt;

  const MachineHistoryModel({
    required this.id,
    required this.machineId,
    required this.machineCode,
    this.machineName = '',
    required this.action,
    required this.operatorId,
    required this.orderId,
    this.notes = '',
    required this.createdAt,
  });

  factory MachineHistoryModel.fromMap(Map<String, dynamic> m) => MachineHistoryModel(
        id: m['_id']?.toString() ?? '',
        machineId: m['machineId']?.toString() ?? '',
        machineCode: m['machineCode'] ?? '',
        machineName: m['machineName'] ?? '',
        action: m['action'] ?? '',
        operatorId: m['operatorId'] ?? '',
        orderId: m['orderId'] ?? '',
        notes: m['notes'] ?? '',
        createdAt: DateTime.tryParse(m['createdAt'] ?? '') ?? DateTime.now(),
      );
}
