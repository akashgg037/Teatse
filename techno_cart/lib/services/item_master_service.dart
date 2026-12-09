import 'package:techno_cart/models/item_master_model.dart';
import 'package:techno_cart/services/api_service.dart';

class ItemMasterService {
  static Future<List<ItemMasterModel>> getItems({String? search}) async {
    try {
      final endpoint = (search != null && search.isNotEmpty)
          ? '/production-items?search=${Uri.encodeComponent(search)}'
          : '/production-items';
      final List res = await ApiService.get(endpoint);
      return res.map((m) => ItemMasterModel.fromMap(m as Map<String, dynamic>)).toList();
    } catch (e) {
      print('Error in ItemMasterService.getItems: $e');
      return [];
    }
  }

  static Future<ItemMasterModel?> getItemById(String id) async {
    if (id.trim().isEmpty) return null;
    try {
      final res = await ApiService.get('/production-items/$id');
      if (res != null && res is Map<String, dynamic>) {
        return ItemMasterModel.fromMap(res);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> addItem(ItemMasterModel item) async {
    try {
      await ApiService.post('/production-items', {
        'itemName': item.name,
        'itemCode': item.itemCode,
        'drawingNo': item.drawingNo,
        'grade': item.grade,
        'unit': item.unit,
        'hsn': item.hsn,
        'sellingPrice': item.sellingPrice > 0 ? item.sellingPrice : item.rate,
        'discount': item.discount,
        'discountType': item.discountType,
        'photos': item.photos,
        'photo': item.photo,
        'documents': item.documents.map((d) => d.toMap()).toList(),
        'notes': item.notes,
      });
      return true;
    } catch (e) {
      print('Error in ItemMasterService.addItem: $e');
      return false;
    }
  }

  static Future<bool> syncItems() async {
    return true;
  }
}
