import 'package:techno_cart/models/purchase_invoice_model.dart';
import 'package:techno_cart/services/api_service.dart';

class PurchaseInvoiceService {
  static Future<List<PurchaseInvoiceModel>> getPurchaseInvoices({String? search, String? status}) async {
    final queryParams = <String>[];
    if (search != null && search.isNotEmpty) queryParams.add('search=${Uri.encodeComponent(search)}');
    if (status != null && status.isNotEmpty && status != 'All') queryParams.add('status=${Uri.encodeComponent(status)}');

    final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
    final response = await ApiService.get('/purchase-invoices$queryString');

    if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .map((i) => PurchaseInvoiceModel.fromJson(i as Map<String, dynamic>))
          .toList();
    } else if (response is List) {
      return response
          .map((i) => PurchaseInvoiceModel.fromJson(i as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<PurchaseInvoiceModel?> getPurchaseInvoiceById(String id) async {
    final response = await ApiService.get('/purchase-invoices/$id');
    if (response is Map && response['data'] != null) {
      return PurchaseInvoiceModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<Map<String, dynamic>?> getNextPurchaseInvoiceNumber() async {
    final response = await ApiService.get('/purchase-invoices/next-number');
    if (response is Map && response['data'] != null) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
    return null;
  }

  static Future<PurchaseInvoiceModel?> createPurchaseInvoice(PurchaseInvoiceModel model) async {
    final response = await ApiService.post('/purchase-invoices', model.toJson());
    if (response is Map && response['data'] != null) {
      return PurchaseInvoiceModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<PurchaseInvoiceModel?> updatePurchaseInvoice(String id, Map<String, dynamic> updateData) async {
    final response = await ApiService.put('/purchase-invoices/$id', updateData);
    if (response is Map && response['data'] != null) {
      return PurchaseInvoiceModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deletePurchaseInvoice(String id) async {
    final response = await ApiService.delete('/purchase-invoices/$id');
    return response != null;
  }
}
