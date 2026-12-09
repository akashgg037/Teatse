import 'package:techno_cart/models/material_issue_model.dart';
import 'package:techno_cart/models/inventory_model.dart';
import 'package:techno_cart/services/api_service.dart';

class InventoryService {
  static Future<List<Map<String, dynamic>>> getPurchaseOrders() async {
    try {
      final List res = await ApiService.get('/inventory/purchases');
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      print('ERROR in getPurchaseOrders: $e');
      return [];
    }
  }

  static Future<List<RawMaterialModel>> getRawMaterials() async {
    try {
      final List res = await ApiService.get('/inventory/raw');
      return res.map((m) {
        return RawMaterialModel(
          id: m['code'] ?? '',
          name: m['name'] ?? '',
          unit: m['unit'] ?? 'Kg',
          availableQty: (m['stock'] ?? 0).toDouble(),
          minStockLevel: (m['minAlert'] ?? 100).toDouble(),
          supplier: m['supplier'] ?? 'Not Specified',
          pieces: (m['pieces'] ?? 0).toInt(),
          feet: (m['feet'] ?? 0).toDouble(),
          meter: (m['meter'] ?? 0).toDouble(),
          grade: m['grade'],
          hardness: m['hardness'],
          dimension: m['dimension'],
          hsn: m['hsn'],
          size: m['size'] ?? '',
          invoiceNo: m['invoiceNo'],
          invoiceDate: m['invoiceDate'] != null ? DateTime.tryParse(m['invoiceDate'].toString()) : null,
          rate: (m['rate'] ?? 0).toDouble(),
          shape: m['shape'] ?? '',
          radius: m['radius'] ?? '',
          width: m['width'] ?? '',
          thickness: m['thickness'] ?? '',
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // Checks for duplicate raw material based on name, grade, size, hsn, unit
  static Future<Map<String, dynamic>> checkDuplicateRawMaterial(Map<String, dynamic> payload) async {
    try {
      final res = await ApiService.post('/inventory/raw/check-duplicate', payload);
      // Expect {exists: bool, material: {...}, totalQty: number}
      return res ?? {};
    } catch (_) {
      return {};
    }
  }

  static Future<bool> checkRawMaterialAvailability(String id) async {
    try {
      final List res = await ApiService.get('/inventory/raw');
      final match = res.firstWhere((m) => m['code'] == id, orElse: () => null);
      if (match != null) {
        return (match['stock'] ?? 0) >= (match['minAlert'] ?? 100);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> raisePurchaseOrder({
    required String supplier,
    String? invoiceNo,
    DateTime? invoiceDate,
    String? invoiceFile,
    required List<Map<String, dynamic>> items,
    double igstPercent = 0,
    double igstAmount = 0,
    double loadingCharges = 0,
    double testingCharges = 0,
    double taxableAmount = 0,
    double totalAmount = 0,
  }) async {
    print("=== FRONTEND SENDING PO ===");
    print("Supplier: $supplier, InvoiceNo: $invoiceNo");
    for (var i = 0; i < items.length; i++) {
      print("Item #${i+1}: ${items[i]}");
    }
    print("==========================");

    await ApiService.post('/inventory/purchase', {
      'supplier': supplier,
      'invoiceNo': invoiceNo,
      'invoiceDate': invoiceDate?.toIso8601String(),
      'invoiceFile': invoiceFile,
      'items': items,
      'igstPercent': igstPercent,
      'igstAmount': igstAmount,
      'loadingCharges': loadingCharges,
      'testingCharges': testingCharges,
      'taxableAmount': taxableAmount,
      'totalAmount': totalAmount,
    });
  }

  static Future<bool> updateRawMaterial({
    required String id,
    required String name,
    required String unit,
    required double stock,
    required double minStockLevel,
    required String supplier,
    String? grade,
    String? size,
    String? hsn,
    String? hardness,
    String? dimension,
    String? shape,
    String? radius,
    String? width,
    String? thickness,
    int? pieces,
  }) async {
    try {
      await ApiService.post('/inventory/raw', {
        'code': id,
        'name': name,
        'unit': unit,
        'stock': stock,
        'minAlert': minStockLevel,
        'supplier': supplier,
        'overwriteStock': true,
        if (grade != null) 'grade': grade,
        if (size != null) 'size': size,
        if (hsn != null) 'hsn': hsn,
        if (hardness != null) 'hardness': hardness,
        if (dimension != null) 'dimension': dimension,
        if (shape != null) 'shape': shape,
        if (radius != null) 'radius': radius,
        if (width != null) 'width': width,
        if (thickness != null) 'thickness': thickness,
        if (pieces != null) 'pieces': pieces,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> adjustRawMaterialStock(String code, double amount) async {
    try {
      await ApiService.post('/inventory/raw/adjust', {
        'code': code,
        'amount': amount,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Re-builds the rawmaterials collection from every purchase order item.
  /// Call this once to fix old grouped data.
  static Future<String> syncFromPOs() async {
    try {
      final res = await ApiService.post('/inventory/sync', {});
      return res['message'] ?? 'Sync complete';
    } catch (e) {
      return 'Sync failed: $e';
    }
  }

  /// Called when a production slip is released.
  /// Deducts [qty] from the matching raw material PO item (by [materialName])
  /// and marks the matching toolkit ([toolName]) as 'In Use'.
  /// Both params are optional — pass only what applies.
  static Future<void> issueForProduction({
    String? materialId,
    String? materialName,
    double qty = 0,
    double pieces = 0,
    double feet = 0,
    double meter = 0,
    String? toolName,
    int toolQty = 1,
    String? operatorName,
    String? orderId,
    String? slipNumber,
    bool isQualityTest = false,
  }) async {
    try {
      await ApiService.post('/inventory/issue', {
        if (materialId != null && materialId.isNotEmpty) 'materialId': materialId,
        if (materialName != null && materialName.isNotEmpty)
          'materialName': materialName,
        'qty': qty,
        'pieces': pieces,
        'feet': feet,
        'meter': meter,
        if (toolName != null && toolName.isNotEmpty) 'toolName': toolName,
        'toolQty': toolQty,
        if (operatorName != null && operatorName.isNotEmpty) 'operatorName': operatorName,
        if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
        if (slipNumber != null && slipNumber.isNotEmpty) 'slipNumber': slipNumber,
        'isQualityTest': isQualityTest,
      });
    } catch (e) {
      print('ERROR in InventoryService.issueForProduction: $e');
    }
  }

  /// Called when production is marked as done/complete.
  /// Returns toolkit tools back to 'In Stock' so they are available for the next production.
  static Future<void> returnToolkitFromProduction({
    required String toolName,
    String? operatorId,
    String? orderId,
    String? condition,
  }) async {
    try {
      await ApiService.post('/inventory/issue/return', {
        'toolName': toolName,
        if (operatorId != null && operatorId.isNotEmpty) 'operatorId': operatorId,
        if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
        if (condition != null && condition.isNotEmpty) 'condition': condition,
      });
    } catch (_) {
      // Non-blocking — toolkit return failure should not stop production completion
    }
  }

  /// Fetch raw material issue history
  static Future<List<MaterialIssueModel>> getMaterialIssueHistory() async {
    try {
      final res = await ApiService.get('/inventory/issue/history');
      if (res is List) {
        return res
            .map((m) => MaterialIssueModel.fromMap(Map<String, dynamic>.from(m as Map)))
            .toList();
      }
      return [];
    } catch (e) {
      print('ERROR in getMaterialIssueHistory: $e');
      return [];
    }
  }

  /// Delete raw material by ID
  static Future<void> deleteRawMaterial(String id) async {
    await ApiService.delete('/inventory/raw/$id');
  }

  /// Delete purchase order by ID (reverses inventory)
  static Future<void> deletePurchaseOrder(String id) async {
    await ApiService.delete('/inventory/purchase/$id');
  }

  /// Returns unused raw material from an early-closed production run
  static Future<void> returnMaterialFromProduction({
    required String materialName,
    double qty = 0,
    double pieces = 0,
    double feet = 0,
    double meter = 0,
    String? operatorName,
    String? orderId,
    String? slipNumber,
  }) async {
    try {
      await ApiService.post('/inventory/issue/return-material', {
        'materialName': materialName,
        'qty': qty,
        'pieces': pieces,
        'feet': feet,
        'meter': meter,
        if (operatorName != null) 'operatorName': operatorName,
        if (orderId != null) 'orderId': orderId,
        if (slipNumber != null) 'slipNumber': slipNumber,
      });
    } catch (e) {
      print('ERROR in returnMaterialFromProduction: $e');
    }
  }
}

