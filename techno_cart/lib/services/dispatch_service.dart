import 'package:techno_cart/models/dispatch_model.dart';
import 'package:techno_cart/services/api_service.dart';

class DispatchService {
  static Future<List<DispatchModel>> getDispatches() async {
    try {
      final List res = await ApiService.get('/dispatch');
      return res.map((d) => DispatchModel.fromMap(d)).toList();
    } catch (_) {
      return [];
    }
  }

  static String getFinancialYearString([DateTime? date]) {
    final d = date ?? DateTime.now();
    final year = d.year;
    final startYr = d.month >= 4 ? year : year - 1;
    final endYr = startYr + 1;
    final s1 = (startYr % 100).toString().padLeft(2, '0');
    final s2 = (endYr % 100).toString().padLeft(2, '0');
    return '$s1-$s2';
  }

  static String generateDispatchId(String orderId) {
    return 'DISP/${getFinancialYearString()}/$orderId/01';
  }

  static String generateChallanNumberForOrder(String orderId) {
    return 'DISP/${getFinancialYearString()}/$orderId/01';
  }

  static Future<String> generateChallanNumber([String? orderId]) async {
    if (orderId != null && orderId.isNotEmpty) {
      return generateChallanNumberForOrder(orderId);
    }
    final list = await getDispatches();
    return 'DISP/${getFinancialYearString()}/DC-${(list.length + 1).toString().padLeft(3, "0")}';
  }

  static Future<String> generateInvoiceNumber() async {
    final list = await getDispatches();
    return 'INV-2026-${(list.length + 1).toString().padLeft(3, "0")}';
  }

  static Future<void> createDispatch(DispatchModel dispatch) async {
    try {
      await ApiService.post('/dispatch', dispatch.toMap());
    } catch (e) {
      throw Exception('Failed to log dispatch: $e');
    }
  }

  static Future<void> updateTrackingId(String dispatchId, String trackingId) async {}

  static Future<void> closeOrder(String orderId) async {}
}
