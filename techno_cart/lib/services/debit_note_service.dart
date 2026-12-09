import 'package:techno_cart/models/debit_note_model.dart';
import 'package:techno_cart/services/api_service.dart';

class DebitNoteService {
  static Future<List<DebitNoteModel>> getDebitNotes({String? search, String? status}) async {
    final queryParams = <String>[];
    if (search != null && search.isNotEmpty) queryParams.add('search=${Uri.encodeComponent(search)}');
    if (status != null && status.isNotEmpty && status != 'All') queryParams.add('status=${Uri.encodeComponent(status)}');

    final queryString = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
    final response = await ApiService.get('/debit-notes$queryString');

    if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .map((i) => DebitNoteModel.fromJson(i as Map<String, dynamic>))
          .toList();
    } else if (response is List) {
      return response
          .map((i) => DebitNoteModel.fromJson(i as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<DebitNoteModel?> getDebitNoteById(String id) async {
    final response = await ApiService.get('/debit-notes/$id');
    if (response is Map && response['data'] != null) {
      return DebitNoteModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<Map<String, dynamic>?> getNextDebitNoteNumber() async {
    final response = await ApiService.get('/debit-notes/next');
    if (response is Map && response['data'] != null) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
    return null;
  }

  static Future<DebitNoteModel?> createDebitNote(DebitNoteModel model) async {
    final response = await ApiService.post('/debit-notes', model.toJson());
    if (response is Map && response['data'] != null) {
      return DebitNoteModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<DebitNoteModel?> updateDebitNote(String id, Map<String, dynamic> updateData) async {
    final response = await ApiService.put('/debit-notes/$id', updateData);
    if (response is Map && response['data'] != null) {
      return DebitNoteModel.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deleteDebitNote(String id) async {
    final response = await ApiService.delete('/debit-notes/$id');
    return response != null;
  }
}
