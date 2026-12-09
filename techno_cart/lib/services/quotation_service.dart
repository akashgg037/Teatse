import 'package:techno_cart/models/quotation_model.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/document_settings_service.dart';

class QuotationService {
  static Future<List<QuotationModel>> getQuotations({String? search, String? status}) async {
    final queryParams = <String>[];
    if (search != null && search.isNotEmpty) queryParams.add('search=${Uri.encodeComponent(search)}');
    if (status != null && status.isNotEmpty && status != 'All') queryParams.add('status=${Uri.encodeComponent(status)}');

    final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
    final response = await ApiService.get('/quotations$queryString');

    if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .map((i) => QuotationModel.fromJson(i as Map<String, dynamic>))
          .toList();
    } else if (response is List) {
      return response
          .map((i) => QuotationModel.fromJson(i as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<Map<String, dynamic>> getNextQuoteNumber() async {
    try {
      final response = await ApiService.get('/quotations/next-number');
      if (response is Map && response['data'] != null) {
        return Map<String, dynamic>.from(response['data']);
      }
    } catch (_) {}
    final docSettings = DocumentSettingsService();
    final p = docSettings.quotationPrefix.isNotEmpty ? docSettings.quotationPrefix : 'TH/Q/';
    final n = docSettings.quotationNextNumber;
    return {
      'prefix': p,
      'number': n,
      'quoteNo': '$p$n',
      'autoIncrement': true,
    };
  }

  static Future<QuotationModel?> getQuotationById(String id) async {
    final response = await ApiService.get('/quotations/$id');
    if (response is Map && response['data'] != null) {
      return QuotationModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<QuotationModel?> createQuotation(QuotationModel model) async {
    final response = await ApiService.post('/quotations', model.toJson());
    if (response is Map && response['data'] != null) {
      return QuotationModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<QuotationModel?> updateQuotation(String id, Map<String, dynamic> updateData) async {
    final response = await ApiService.put('/quotations/$id', updateData);
    if (response is Map && response['data'] != null) {
      return QuotationModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deleteQuotation(String id) async {
    final response = await ApiService.delete('/quotations/$id');
    return response != null;
  }
}
