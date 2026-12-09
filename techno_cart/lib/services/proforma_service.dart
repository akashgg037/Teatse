import 'package:techno_cart/models/proforma_model.dart';
import 'package:techno_cart/services/api_service.dart';

class ProformaService {
  static Future<List<ProformaModel>> getProformaInvoices({String? search, String? status}) async {
    final queryParams = <String>[];
    if (search != null && search.isNotEmpty) queryParams.add('search=${Uri.encodeComponent(search)}');
    if (status != null && status.isNotEmpty && status != 'All') queryParams.add('status=${Uri.encodeComponent(status)}');

    final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
    final response = await ApiService.get('/proforma-invoices$queryString');

    if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .map((i) => ProformaModel.fromJson(i as Map<String, dynamic>))
          .toList();
    } else if (response is List) {
      return response
          .map((i) => ProformaModel.fromJson(i as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<ProformaModel?> getProformaById(String id) async {
    final response = await ApiService.get('/proforma-invoices/$id');
    if (response is Map && response['data'] != null) {
      return ProformaModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<Map<String, dynamic>?> getNextProformaNumber() async {
    final response = await ApiService.get('/proforma-invoices/next-number');
    if (response is Map && response['data'] != null) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
    return null;
  }

  static Future<ProformaModel?> createProforma(ProformaModel model) async {
    final response = await ApiService.post('/proforma-invoices', model.toJson());
    if (response is Map && response['data'] != null) {
      return ProformaModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ProformaModel?> updateProforma(String id, Map<String, dynamic> updateData) async {
    final response = await ApiService.put('/proforma-invoices/$id', updateData);
    if (response is Map && response['data'] != null) {
      return ProformaModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deleteProforma(String id) async {
    final response = await ApiService.delete('/proforma-invoices/$id');
    return response != null;
  }
}
