import 'package:techno_cart/models/tool_model.dart';
import 'package:techno_cart/services/api_service.dart';

class ToolService {
  // ── GET all ToolKits ────────────────────────────────────────────────────────
  static Future<List<ToolKitModel>> getToolKits() async {
    try {
      final List res = await ApiService.get('/inventory/tools');
      if (res.isEmpty) return [];

      return res.map((t) => ToolKitModel.fromMap(t as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<ToolKitModel?> getToolKitByProductId(String productId) async {
    final kits = await getToolKits();
    try {
      return kits.firstWhere((k) => k.productId == productId);
    } catch (_) {
      return null;
    }
  }

  // ── ADD a new ToolKit ───────────────────────────────────────────────────────
  static Future<void> addToolKit(ToolKitModel toolkit) async {
    await ApiService.post('/inventory/tools', toolkit.toMap());
  }

  // ── UPDATE an existing ToolKit ──────────────────────────────────────────────
  static Future<void> updateToolKit(ToolKitModel toolkit) async {
    if (toolkit.mongoId.isEmpty) return;
    await ApiService.put('/inventory/tools/${toolkit.mongoId}', toolkit.toMap());
  }

  // ── DELETE a ToolKit ────────────────────────────────────────────────────────
  static Future<void> deleteToolKit(String mongoId) async {
    if (mongoId.isEmpty) return;
    await ApiService.delete('/inventory/tools/$mongoId');
  }
}
