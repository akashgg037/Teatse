import 'package:techno_cart/models/tool_master_model.dart';
import 'package:techno_cart/models/tool_history_model.dart';
import 'package:techno_cart/services/api_service.dart';

class ToolMasterService {
  static Future<List<ToolMasterModel>> getTools() async {
    try {
      final List res = await ApiService.get('/tools');
      return res.map((t) => ToolMasterModel.fromMap(t as Map<String, dynamic>)).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<bool> addTool(ToolMasterModel tool) async {
    try {
      await ApiService.post('/tools', tool.toMap());
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<bool> updateTool(ToolMasterModel tool) async {
    if (tool.id.isEmpty) return false;
    try {
      await ApiService.put('/tools/${tool.id}', tool.toMap());
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<bool> deleteTool(String id) async {
    if (id.isEmpty) return false;
    try {
      await ApiService.delete('/tools/$id');
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> bulkImportTools(List<Map<String, dynamic>> tools) async {
    try {
      final res = await ApiService.post('/tools/bulk-import', {'tools': tools});
      return res is Map<String, dynamic> ? res : {'success': true, 'message': 'Bulk import successful'};
    } catch (e) {
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> parseToolFile({required String fileName, required String base64}) async {
    try {
      final res = await ApiService.post('/tools/parse-file', {
        'fileName': fileName,
        'base64': base64,
      });
      if (res is Map && res['tools'] is List) {
        return (res['tools'] as List).map((t) => Map<String, dynamic>.from(t)).toList();
      }
      return [];
    } catch (e) {
      rethrow;
    }
  }

  static Future<List<ToolHistoryModel>> getToolHistory() async {
    try {
      final List res = await ApiService.get('/tools/history');
      return res.map((t) => ToolHistoryModel.fromMap(t as Map<String, dynamic>)).toList();
    } catch (e) {
      print('ERROR in getToolHistory: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>> reissueTool({
    required String toolCode,
    required String toolName,
    required int quantity,
    required String orderId,
    String? operatorName,
    String? machineName,
    String? reason,
    String? issuedBy,
    String? notes,
  }) async {
    try {
      final res = await ApiService.post('/tools/reissue', {
        'toolCode': toolCode,
        'toolName': toolName,
        'quantity': quantity,
        'orderId': orderId,
        'operatorName': operatorName ?? '',
        'machineName': machineName ?? '',
        'reason': reason ?? '',
        'issuedBy': issuedBy ?? '',
        'notes': notes ?? '',
      });
      return res is Map<String, dynamic> ? res : {'success': true};
    } catch (e) {
      print('ERROR in reissueTool: $e');
      return {'success': false, 'error': e.toString()};
    }
  }
}
