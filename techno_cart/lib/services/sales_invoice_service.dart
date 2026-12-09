import 'package:techno_cart/models/sales_invoice_model.dart';
import 'package:techno_cart/services/api_service.dart';

class SalesInvoiceService {
  static Future<List<SalesInvoiceModel>> getSalesInvoices({String? search, String? status}) async {
    try {
      final queryParams = <String>[];
      if (search != null && search.isNotEmpty) queryParams.add('search=${Uri.encodeComponent(search)}');
      if (status != null && status.isNotEmpty && status != 'All') queryParams.add('status=${Uri.encodeComponent(status)}');

      final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
      final response = await ApiService.get('/sales-invoices$queryString');

      if (response is Map && response['data'] is List) {
        return (response['data'] as List)
            .map((i) => SalesInvoiceModel.fromJson(i as Map<String, dynamic>))
            .toList();
      } else if (response is List) {
        return response
            .map((i) => SalesInvoiceModel.fromJson(i as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<SalesInvoiceModel?> getSalesInvoiceById(String id) async {
    final response = await ApiService.get('/sales-invoices/$id');
    if (response is Map && response['data'] != null) {
      return SalesInvoiceModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<Map<String, dynamic>?> getNextInvoiceNumber() async {
    final response = await ApiService.get('/sales-invoices/next-number');
    if (response is Map && response['data'] != null) {
      return response['data'] as Map<String, dynamic>;
    }
    return null;
  }

  static Future<SalesInvoiceModel?> createSalesInvoice(SalesInvoiceModel model) async {
    final response = await ApiService.post('/sales-invoices', model.toJson());
    if (response is Map && response['data'] != null) {
      return SalesInvoiceModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<SalesInvoiceModel?> updateSalesInvoice(String id, Map<String, dynamic> updateData) async {
    final response = await ApiService.put('/sales-invoices/$id', updateData);
    if (response is Map && response['data'] != null) {
      return SalesInvoiceModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deleteSalesInvoice(String id) async {
    final response = await ApiService.delete('/sales-invoices/$id');
    return response != null;
  }
}
