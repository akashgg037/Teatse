import 'package:techno_cart/models/machine_model.dart';
import 'package:techno_cart/models/machine_history_model.dart';
import 'package:techno_cart/services/api_service.dart';

class MachineService {
  static Future<List<MachineModel>> getMachines() async {
    try {
      final List res = await ApiService.get('/machines');
      return res.map((m) => MachineModel.fromMap(m as Map<String, dynamic>)).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<bool> addMachine(MachineModel machine) async {
    try {
      await ApiService.post('/machines', machine.toMap());
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<bool> updateMachine(MachineModel machine) async {
    if (machine.id.isEmpty) return false;
    try {
      await ApiService.put('/machines/${machine.id}', machine.toMap());
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<bool> updateMachineStatus(String id, String status) async {
    if (id.isEmpty) return false;
    try {
      await ApiService.put('/machines/$id', {'status': status});
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<bool> deleteMachine(String id) async {
    if (id.isEmpty) return false;
    try {
      await ApiService.delete('/machines/$id');
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<List<MachineHistoryModel>> getMachineHistory() async {
    try {
      final List res = await ApiService.get('/machines/history');
      return res.map((m) => MachineHistoryModel.fromMap(m as Map<String, dynamic>)).toList();
    } catch (e) {
      return [];
    }
  }
}
