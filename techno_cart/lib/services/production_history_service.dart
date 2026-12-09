import 'package:techno_cart/models/production_history_model.dart';
import 'package:techno_cart/services/api_service.dart';

class ProductionHistoryService {
  /// Fetches production history logs from backend GET /api/production-history
  static Future<List<ProductionHistoryModel>> getProductionHistory({
    String? orderId,
    String? operatorName,
    String? itemName,
    String? actionType,
    int? limit,
  }) async {
    try {
      final queryParams = <String>[];
      if (orderId != null && orderId.isNotEmpty) queryParams.add('orderId=${Uri.encodeComponent(orderId)}');
      if (operatorName != null && operatorName.isNotEmpty) queryParams.add('operatorName=${Uri.encodeComponent(operatorName)}');
      if (itemName != null && itemName.isNotEmpty) queryParams.add('itemName=${Uri.encodeComponent(itemName)}');
      if (actionType != null && actionType.isNotEmpty) queryParams.add('actionType=${Uri.encodeComponent(actionType)}');
      if (limit != null) queryParams.add('limit=$limit');

      final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
      final response = await ApiService.get('/production-history$queryString');

      if (response is List) {
        return response
            .map((item) => ProductionHistoryModel.fromJson(item as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      print('Error fetching production history: $e');
      return [];
    }
  }

  /// Create a new production history log via POST /api/production-history
  static Future<ProductionHistoryModel?> createProductionHistoryLog(Map<String, dynamic> payload) async {
    try {
      final response = await ApiService.post('/production-history', payload);
      if (response is Map<String, dynamic>) {
        return ProductionHistoryModel.fromJson(response);
      }
      return null;
    } catch (e) {
      print('Error creating production history log: $e');
      return null;
    }
  }
}
