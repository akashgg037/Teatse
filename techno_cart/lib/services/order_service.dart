import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/services/api_service.dart';

class OrderService {
  static Future<List<OrderModel>> getOrders() async {
    try {
      final List res = await ApiService.get('/orders');
      final orders = <OrderModel>[];
      for (var o in res) {
        try {
          if (o is Map<String, dynamic>) {
            orders.add(OrderModel.fromMap(o));
          } else if (o is Map) {
            orders.add(OrderModel.fromMap(Map<String, dynamic>.from(o)));
          }
        } catch (e) {
          // Skip invalid single order without dropping other orders
        }
      }
      return orders;
    } catch (_) {
      return [];
    }
  }
  static Future<List<OrderHistoryModel>> getOrderHistory() async {
    try {
      final List res = await ApiService.get('/orders/history');
      return res.map((h) => OrderHistoryModel.fromMap(h)).toList();
    } catch (_) {
      return [];
    }
  }
  static Future<OrderModel?> getOrderById(String id) async {
    try {
      final List res = await ApiService.get('/orders');
      final match = res.firstWhere((o) => o['orderId'] == id, orElse: () => null);
      if (match != null) {
        return OrderModel.fromMap(match);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> createOrder(OrderModel order) async {
    try {
      await ApiService.post('/orders', order.toMap());
    } catch (e) {
      throw Exception('Failed to create order: $e');
    }
  }

  static Future<void> updateOrderStep(String orderId, int step, String status) async {
    try {
      await ApiService.put('/orders/$orderId', {
        'currentStep': step,
        'status': status,
      });
    } catch (e) {
      throw Exception('Failed to update order step: $e');
    }
  }

  static Future<void> updateOrderPlanningDetails({
    required String orderId,
    required int step,
    required String status,
    required String machine,
    required String operator,
    required String startDate,
    required String endDate,
    String? programFileName,
    String? issuedMaterialName,
    double? issuedMaterialQty,
    String? issuedToolKitName,
    int? issuedToolQty,
  }) async {
    try {
      await ApiService.put('/orders/$orderId', {
        'currentStep': step,
        'status': status,
        'assignedMachine': machine,
        'assignedOperator': operator,
        'targetStartDate': startDate,
        'targetEndDate': endDate,
        if (programFileName != null) 'programFileName': programFileName,
        if (issuedMaterialName != null) 'issuedMaterialName': issuedMaterialName,
        if (issuedMaterialQty != null) 'issuedMaterialQty': issuedMaterialQty,
        if (issuedToolKitName != null) 'issuedToolKitName': issuedToolKitName,
        if (issuedToolQty != null) 'issuedToolQty': issuedToolQty,
      });
    } catch (e) {
      throw Exception('Failed to update planning: $e');
    }
  }

  static Future<void> toggleProduction(String orderId, bool isSent) async {
    try {
      await ApiService.put('/orders/$orderId', {
        'isSentToProduction': isSent,
      });
    } catch (e) {
      throw Exception('Failed to toggle production: $e');
    }
  }

  static Future<void> updateOrder(OrderModel order) async {
    try {
      await ApiService.put('/orders/${order.orderId}', order.toMap());
    } catch (e) {
      throw Exception('Failed to update order: $e');
    }
  }

  static Future<void> updateProductChecklist({
    required OrderModel order,
    required OrderItemModel? item,
    bool? programmingDone,
    bool? cncDone,
    bool? millingDone,
    bool? turningDone,
    bool? drillingDone,
    bool? finishingDone,
    int? nextSingleProductStep,
  }) async {
    if (item != null) {
      final mutableItems = List<OrderItemModel>.from(order.items);
      final idx = mutableItems.indexWhere((i) => i.name == item.name);
      if (idx != -1) {
        final existing = mutableItems[idx];
        mutableItems[idx] = OrderItemModel(
          name: existing.name,
          rate: existing.rate,
          quantity: existing.quantity,
          amount: existing.amount,
          assignedMachine: existing.assignedMachine,
          assignedOperator: existing.assignedOperator,
          productionStatus: existing.productionStatus,
          programFileName: existing.programFileName,
          programmingDone: programmingDone ?? existing.programmingDone,
          cncDone: cncDone ?? existing.cncDone,
          millingDone: millingDone ?? existing.millingDone,
          turningDone: turningDone ?? existing.turningDone,
          drillingDone: drillingDone ?? existing.drillingDone,
          finishingDone: finishingDone ?? existing.finishingDone,
        );
        await updateOrder(order.copyWith(items: mutableItems));
      }
    } else {
      if (nextSingleProductStep != null) {
        await updateOrderStep(order.orderId, nextSingleProductStep, 'in_production');
      }
    }
  }

  static Future<void> deleteOrder(String orderId) async {
    try {
      await ApiService.delete('/orders/$orderId');
    } catch (e) {
      throw Exception('Failed to delete order: $e');
    }
  }

  static Future<void> updateDispatchProgress({
    required String orderId,
    bool? challanGenerated,
    bool? logisticsSubmitted,
    String? lrNumber,
    String? transportMode,
    String? expectedDeliveryDate,
    String? logisticsRemarks,
  }) async {
    try {
      final Map<String, dynamic> data = {};
      if (challanGenerated != null) data['challanGenerated'] = challanGenerated;
      if (logisticsSubmitted != null) data['logisticsSubmitted'] = logisticsSubmitted;
      if (lrNumber != null) data['lrNumber'] = lrNumber;
      if (transportMode != null) data['transportMode'] = transportMode;
      if (expectedDeliveryDate != null) data['expectedDeliveryDate'] = expectedDeliveryDate;
      if (logisticsRemarks != null) data['logisticsRemarks'] = logisticsRemarks;

      if (data.isNotEmpty) {
        await ApiService.put('/orders/$orderId', data);
      }
    } catch (e) {
      throw Exception('Failed to update dispatch progress: $e');
    }
  }
}
