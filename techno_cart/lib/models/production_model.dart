class ProductionSlipModel {
  final String slipId;
  final String orderId;
  final String operatorId;
  final String operatorName;
  final String machineId;
  final String programName;
  final DateTime issuedAt;
  final String status; // issued | in_progress | completed

  const ProductionSlipModel({
    required this.slipId,
    required this.orderId,
    required this.operatorId,
    required this.operatorName,
    required this.machineId,
    required this.programName,
    required this.issuedAt,
    required this.status,
  });

  factory ProductionSlipModel.fromMap(Map<String, dynamic> m) =>
      ProductionSlipModel(
        slipId: m['slipId'] ?? '',
        orderId: m['orderId'] ?? '',
        operatorId: m['operatorId'] ?? '',
        operatorName: m['operatorName'] ?? '',
        machineId: m['machineId'] ?? '',
        programName: m['programName'] ?? '',
        issuedAt: DateTime.tryParse(m['issuedAt'] ?? '') ?? DateTime.now(),
        status: m['status'] ?? 'issued',
      );
}

class MachineModel {
  final String id;
  final String name;
  final String type;
  final bool isSetup;
  final String? currentProgram;

  const MachineModel({
    required this.id,
    required this.name,
    required this.type,
    required this.isSetup,
    this.currentProgram,
  });

  factory MachineModel.fromMap(Map<String, dynamic> m) => MachineModel(
        id: m['id'] ?? '',
        name: m['name'] ?? '',
        type: m['type'] ?? '',
        isSetup: m['isSetup'] ?? false,
        currentProgram: m['currentProgram'],
      );
}

class ProductionBatchModel {
  final String batchId;
  final String orderId;
  final int targetQty;
  final int producedQty;
  final int rejectedQty;
  final DateTime startTime;
  final DateTime? endTime;
  final String status; // running | paused | completed

  const ProductionBatchModel({
    required this.batchId,
    required this.orderId,
    required this.targetQty,
    required this.producedQty,
    required this.rejectedQty,
    required this.startTime,
    this.endTime,
    required this.status,
  });

  int get goodQty => producedQty - rejectedQty;
  double get progressPercent => targetQty > 0 ? producedQty / targetQty : 0;

  factory ProductionBatchModel.fromMap(Map<String, dynamic> m) =>
      ProductionBatchModel(
        batchId: m['batchId'] ?? '',
        orderId: m['orderId'] ?? '',
        targetQty: m['targetQty'] ?? 0,
        producedQty: m['producedQty'] ?? 0,
        rejectedQty: m['rejectedQty'] ?? 0,
        startTime: DateTime.tryParse(m['startTime'] ?? '') ?? DateTime.now(),
        endTime: m['endTime'] != null ? DateTime.tryParse(m['endTime']) : null,
        status: m['status'] ?? 'running',
      );
}
