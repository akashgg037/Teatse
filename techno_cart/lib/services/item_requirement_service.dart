import 'package:techno_cart/models/item_requirement_model.dart';
import 'package:techno_cart/services/api_service.dart';

class ItemRequirementService {
  static Future<List<ItemRequirementModel>> getItemRequirements({String? search}) async {
    try {
      final endpoint = (search != null && search.isNotEmpty)
          ? '/item-requirements?search=${Uri.encodeComponent(search)}'
          : '/item-requirements';
      final List res = await ApiService.get(endpoint);
      return res.map((m) => ItemRequirementModel.fromMap(Map<String, dynamic>.from(m as Map))).toList();
    } catch (e) {
      print('Error in getItemRequirements: $e');
      return [];
    }
  }

  static Future<ItemRequirementModel?> getItemRequirementByName(String name) async {
    if (name.trim().isEmpty) return null;
    try {
      final encodedName = Uri.encodeComponent(name.trim());
      final res = await ApiService.get('/item-requirements/by-name/$encodedName');
      if (res != null && res is Map) {
        return ItemRequirementModel.fromMap(Map<String, dynamic>.from(res));
      }
      return null;
    } catch (e) {
      // Return null on 404 or missing config
      return null;
    }
  }

  static Future<ItemRequirementModel?> getItemRequirementByCode(String code) async {
    if (code.trim().isEmpty) return null;
    try {
      final encodedCode = Uri.encodeComponent(code.trim());
      final res = await ApiService.get('/item-requirements/by-code/$encodedCode');
      if (res != null && res is Map) {
        return ItemRequirementModel.fromMap(Map<String, dynamic>.from(res));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<ItemRequirementModel?> getItemRequirementById(String id) async {
    if (id.trim().isEmpty) return null;
    try {
      final res = await ApiService.get('/item-requirements/$id');
      if (res != null && res is Map) {
        return ItemRequirementModel.fromMap(Map<String, dynamic>.from(res));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> addItemRequirement(ItemRequirementModel item) async {
    try {
      await ApiService.post('/item-requirements', item.toMap());
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<bool> updateItemRequirement(ItemRequirementModel item) async {
    if (item.id.isEmpty) return false;
    try {
      await ApiService.put('/item-requirements/${item.id}', item.toMap());
      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<bool> deleteItemRequirement(String id) async {
    if (id.isEmpty) return false;
    try {
      await ApiService.delete('/item-requirements/$id');
      return true;
    } catch (e) {
      rethrow;
    }
  }
}
