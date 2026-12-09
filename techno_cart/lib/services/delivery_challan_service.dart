import 'package:techno_cart/models/delivery_challan_model.dart';
import 'package:techno_cart/services/api_service.dart';

class DeliveryChallanService {
  static Future<List<DeliveryChallanModel>> getDeliveryChallans({String? search}) async {
    final queryParams = <String>[];
    if (search != null && search.isNotEmpty) queryParams.add('search=${Uri.encodeComponent(search)}');

    final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
    final response = await ApiService.get('/delivery-challans$queryString');

    if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .map((i) => DeliveryChallanModel.fromJson(i as Map<String, dynamic>))
          .toList();
    } else if (response is List) {
      return response
          .map((i) => DeliveryChallanModel.fromJson(i as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<DeliveryChallanModel?> getDeliveryChallanById(String id) async {
    final response = await ApiService.get('/delivery-challans/$id');
    if (response is Map && response['data'] != null) {
      return DeliveryChallanModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<String?> getNextChallanNumber() async {
    final response = await ApiService.get('/delivery-challans/next');
    if (response is Map && response['data'] != null && response['data']['challanNo'] != null) {
      return response['data']['challanNo'].toString();
    }
    return null;
  }

  static Future<DeliveryChallanModel?> createDeliveryChallan(DeliveryChallanModel model) async {
    final response = await ApiService.post('/delivery-challans', model.toJson());
    if (response is Map && response['data'] != null) {
      return DeliveryChallanModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<DeliveryChallanModel?> updateDeliveryChallan(String id, Map<String, dynamic> updateData) async {
    final response = await ApiService.put('/delivery-challans/$id', updateData);
    if (response is Map && response['data'] != null) {
      return DeliveryChallanModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deleteDeliveryChallan(String id) async {
    final response = await ApiService.delete('/delivery-challans/$id');
    return response != null;
  }
}
