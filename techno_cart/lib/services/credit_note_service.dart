import 'package:techno_cart/models/credit_note_model.dart';
import 'package:techno_cart/services/api_service.dart';

class CreditNoteService {
  static Future<List<CreditNoteModel>> getCreditNotes({String? search, String? status}) async {
    final queryParams = <String>[];
    if (search != null && search.isNotEmpty) queryParams.add('search=${Uri.encodeComponent(search)}');
    if (status != null && status.isNotEmpty && status != 'All') queryParams.add('status=${Uri.encodeComponent(status)}');

    final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
    final response = await ApiService.get('/credit-notes$queryString');

    if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .map((i) => CreditNoteModel.fromJson(i as Map<String, dynamic>))
          .toList();
    } else if (response is List) {
      return response
          .map((i) => CreditNoteModel.fromJson(i as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<CreditNoteModel?> getCreditNoteById(String id) async {
    final response = await ApiService.get('/credit-notes/$id');
    if (response is Map && response['data'] != null) {
      return CreditNoteModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<Map<String, dynamic>?> getNextCreditNoteNumber() async {
    final response = await ApiService.get('/credit-notes/next');
    if (response is Map && response['data'] != null) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
    return null;
  }

  static Future<CreditNoteModel?> createCreditNote(CreditNoteModel model) async {
    final response = await ApiService.post('/credit-notes', model.toJson());
    if (response is Map && response['data'] != null) {
      return CreditNoteModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<CreditNoteModel?> updateCreditNote(String id, Map<String, dynamic> updateData) async {
    final response = await ApiService.put('/credit-notes/$id', updateData);
    if (response is Map && response['data'] != null) {
      return CreditNoteModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deleteCreditNote(String id) async {
    final response = await ApiService.delete('/credit-notes/$id');
    return response != null;
  }
}
