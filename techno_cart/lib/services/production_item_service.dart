import 'package:techno_cart/models/production_item_model.dart';
import 'package:techno_cart/services/api_service.dart';

class ProductionItemService {
  static Future<List<ProductionItemModel>> getProductionItems({
    String? search,
    String? stockStatus,
    String? itemType,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }
      if (stockStatus != null && stockStatus.isNotEmpty && stockStatus != 'all') {
        queryParams['stockStatus'] = stockStatus;
      }
      if (itemType != null && itemType.isNotEmpty && itemType != 'all') {
        queryParams['itemType'] = itemType;
      }

      String endpoint = '/production-items';
      if (queryParams.isNotEmpty) {
        final uri = Uri(path: endpoint, queryParameters: queryParams);
        endpoint = uri.toString();
      }

      final List res = await ApiService.get(endpoint);
      return res.map((m) => ProductionItemModel.fromMap(m as Map<String, dynamic>)).toList();
    } catch (e) {
      print('Error in ProductionItemService.getProductionItems: $e');
      return [];
    }
  }

  static Future<ProductionItemModel?> getProductionItemById(String id) async {
    if (id.trim().isEmpty) return null;
    try {
      final res = await ApiService.get('/production-items/$id');
      if (res != null && res is Map<String, dynamic>) {
        return ProductionItemModel.fromMap(res);
      }
      return null;
    } catch (e) {
      print('Error in ProductionItemService.getProductionItemById: $e');
      return null;
    }
  }

  static Future<bool> addProductionItem(ProductionItemModel item) async {
    try {
      await ApiService.post('/production-items', item.toMap());
      return true;
    } catch (e) {
      print('Error in ProductionItemService.addProductionItem: $e');
      rethrow;
    }
  }

  static Future<bool> updateProductionItem(ProductionItemModel item) async {
    try {
      await ApiService.put('/production-items/${item.id}', item.toMap());
      return true;
    } catch (e) {
      print('Error in ProductionItemService.updateProductionItem: $e');
      rethrow;
    }
  }

  static Future<bool> adjustStock({
    required String id,
    required double changeQty,
    required String type, // 'ADD', 'DEDUCT', 'SET'
    String reason = '',
  }) async {
    try {
      await ApiService.patch('/production-items/$id/stock', {
        'changeQty': changeQty,
        'type': type,
        'reason': reason,
      });
      return true;
    } catch (e) {
      print('Error in ProductionItemService.adjustStock: $e');
      return false;
    }
  }

  static Future<bool> adjustSpareStock({
    required String id,
    required double changeQty,
    required String type, // 'SPARE_ADD', 'SPARE_DEDUCT', 'SET'
    String reason = '',
  }) async {
    try {
      await ApiService.patch('/production-items/$id/spare-stock', {
        'changeQty': changeQty,
        'type': type,
        'reason': reason,
      });
      return true;
    } catch (e) {
      print('Error in ProductionItemService.adjustSpareStock: $e');
      return false;
    }
  }

  static Future<bool> fulfillCustomerFromSpare({
    required String id,
    required String customerName,
    required String orderId,
    required double qty,
    String reasonType = 'Replacement',
    String notes = '',
  }) async {
    try {
      await ApiService.post('/production-items/$id/fulfill-customer-spare', {
        'customerName': customerName,
        'orderId': orderId,
        'qty': qty,
        'reasonType': reasonType,
        'notes': notes,
      });
      return true;
    } catch (e) {
      print('Error in ProductionItemService.fulfillCustomerFromSpare: $e');
      return false;
    }
  }

  static Future<bool> deleteProductionItem(String id) async {
    try {
      await ApiService.delete('/production-items/$id');
      return true;
    } catch (e) {
      print('Error in ProductionItemService.deleteProductionItem: $e');
      return false;
    }
  }
}
