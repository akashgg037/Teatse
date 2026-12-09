import 'package:techno_cart/models/unit_master_model.dart';
import 'package:techno_cart/services/api_service.dart';

class UnitMasterService {
  /// Fetch all units (auto-seeds defaults on backend if empty)
  static Future<List<UnitMasterModel>> getUnits() async {
    try {
      final List res = await ApiService.get('/units');
      return res.map((m) => UnitMasterModel.fromMap(m as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Add a new unit
  static Future<UnitMasterModel?> addUnit(String name, {String description = ''}) async {
    try {
      final res = await ApiService.post('/units', {'name': name, 'description': description});
      return UnitMasterModel.fromMap(res as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Update an existing unit
  static Future<UnitMasterModel?> updateUnit(
      String id, String name, {String description = ''}) async {
    try {
      final res = await ApiService.put('/units/$id', {'name': name, 'description': description});
      return UnitMasterModel.fromMap(res as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Delete a unit by id
  static Future<bool> deleteUnit(String id) async {
    try {
      await ApiService.delete('/units/$id');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Toggle unit default setting
  static Future<bool> setDefaultUnit(String id) async {
    try {
      await ApiService.put('/units/$id/default', {});
      return true;
    } catch (_) {
      return false;
    }
  }
}
