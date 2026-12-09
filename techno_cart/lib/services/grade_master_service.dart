import 'package:techno_cart/models/grade_master_model.dart';
import 'package:techno_cart/services/api_service.dart';

class GradeMasterService {
  /// Fetch all grades (auto-seeds defaults on backend if empty)
  static Future<List<GradeMasterModel>> getGrades() async {
    try {
      final List res = await ApiService.get('/grades');
      return res.map((m) => GradeMasterModel.fromMap(m as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Add a new grade
  static Future<GradeMasterModel?> addGrade(String name, {String description = ''}) async {
    try {
      final res = await ApiService.post('/grades', {'name': name, 'description': description});
      return GradeMasterModel.fromMap(res as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Update an existing grade
  static Future<GradeMasterModel?> updateGrade(
      String id, String name, {String description = ''}) async {
    try {
      final res = await ApiService.put('/grades/$id', {'name': name, 'description': description});
      return GradeMasterModel.fromMap(res as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Delete a grade by id
  static Future<bool> deleteGrade(String id) async {
    try {
      await ApiService.delete('/grades/$id');
      return true;
    } catch (_) {
      return false;
    }
  }
}
