import 'package:techno_cart/models/production_model.dart';

class ProductionService {
  static final List<ProductionBatchModel> _batches = [
    ProductionBatchModel(batchId: 'B001', orderId: 'ORD-001', targetQty: 500, producedQty: 320, rejectedQty: 8,  startTime: DateTime(2026,7,30,8,0), status: 'running'),
    ProductionBatchModel(batchId: 'B002', orderId: 'ORD-005', targetQty: 80,  producedQty: 80,  rejectedQty: 12, startTime: DateTime(2026,7,29,9,0), endTime: DateTime(2026,7,29,17,0), status: 'completed'),
  ];

  static final List<MachineModel> _machines = [
    MachineModel(id: 'M01', name: 'CNC Machine 1',  type: 'CNC',   isSetup: true,  currentProgram: 'PROG_A_v2'),
    MachineModel(id: 'M02', name: 'CNC Machine 2',  type: 'CNC',   isSetup: false),
    MachineModel(id: 'M03', name: 'Lathe Machine',  type: 'Lathe', isSetup: true,  currentProgram: 'LATHE_01'),
    MachineModel(id: 'M04', name: 'Milling Machine',type: 'Mill',  isSetup: false),
  ];

  static Future<List<MachineModel>> getMachines() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.from(_machines);
  }

  static Future<List<ProductionBatchModel>> getBatches() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.from(_batches);
  }

  static Future<ProductionSlipModel> generateSlip(String orderId, String operatorName, String machineId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return ProductionSlipModel(
      slipId: 'SLP-${DateTime.now().millisecondsSinceEpoch}',
      orderId: orderId,
      operatorId: 'OP01',
      operatorName: operatorName,
      machineId: machineId,
      programName: 'AUTO_PROG',
      issuedAt: DateTime.now(),
      status: 'issued',
    );
  }

  static Future<void> startProduction(String orderId, int targetQty) async {
    await Future.delayed(const Duration(milliseconds: 400));
    _batches.add(ProductionBatchModel(
      batchId: 'B${_batches.length + 1}',
      orderId: orderId,
      targetQty: targetQty,
      producedQty: 0,
      rejectedQty: 0,
      startTime: DateTime.now(),
      status: 'running',
    ));
  }
}
