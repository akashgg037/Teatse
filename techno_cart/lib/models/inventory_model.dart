class RawMaterialModel {
  final String id;
  final String name;
  final String unit;
  final double availableQty;
  final double minStockLevel;
  final String? supplier;
  final String? grade;
  final String? hardness;
  final String? dimension;
  final int pieces;
  final double feet;
  final double meter;
  final String? hsn;
  final String size;
  final String? invoiceNo;
  final DateTime? invoiceDate;
  final String? invoiceFile;
  final double rate;
  final String? shape;
  final String? radius;
  final String? width;
  final String? thickness;

  const RawMaterialModel({
    required this.id,
    required this.name,
    required this.unit,
    required this.availableQty,
    required this.minStockLevel,
    this.supplier,
    this.grade,
    this.hardness,
    this.dimension,
    this.pieces = 0,
    this.feet = 0.0,
    this.meter = 0.0,
    this.hsn,
    this.size = '',
    this.invoiceNo,
    this.invoiceDate,
    this.invoiceFile,
    this.rate = 0.0,
    this.shape = '',
    this.radius = '',
    this.width = '',
    this.thickness = '',
  });

  bool get isAvailable => availableQty >= minStockLevel;

  factory RawMaterialModel.fromMap(Map<String, dynamic> m) => RawMaterialModel(
        id: m['id'] ?? '',
        name: m['name'] ?? '',
        unit: m['unit'] ?? '',
        hsn: m['hsn'] ?? '',
        availableQty: (m['availableQty'] ?? 0).toDouble(),
        minStockLevel: (m['minStockLevel'] ?? 0).toDouble(),
        supplier: m['supplier'],
        grade: m['grade'],
        hardness: m['hardness'],
        dimension: m['dimension'],
        pieces: (m['pieces'] ?? 0).toInt(),
        feet: (m['feet'] ?? 0).toDouble(),
        meter: (m['meter'] ?? 0).toDouble(),
        size: m['size'] ?? '',
        invoiceNo: m['invoiceNo'],
        invoiceDate: m['invoiceDate'] != null ? DateTime.tryParse(m['invoiceDate'].toString()) : null,
        invoiceFile: m['invoiceFile'],
        rate: (m['rate'] ?? 0).toDouble(),
        shape: m['shape'] ?? '',
        radius: m['radius'] ?? '',
        width: m['width'] ?? '',
        thickness: m['thickness'] ?? '',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'unit': unit,
        'availableQty': availableQty,
        'minStockLevel': minStockLevel,
        'hsn': hsn,
        'supplier': supplier,
        'grade': grade,
        'hardness': hardness,
        'dimension': dimension,
        'pieces': pieces,
        'feet': feet,
        'meter': meter,
        'size': size,
        'invoiceNo': invoiceNo,
        'invoiceDate': invoiceDate?.toIso8601String(),
        'invoiceFile': invoiceFile,
        'rate': rate,
        'shape': shape,
        'radius': radius,
        'width': width,
        'thickness': thickness,
      };
}


class PurchaseOrderModel {
  final String poId;
  final String itemId;
  final String itemName;
  final double quantity;
  final String unit;
  final String supplier;
  final DateTime expectedDate;
  final String status; // pending | ordered | received

  const PurchaseOrderModel({
    required this.poId,
    required this.itemId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.supplier,
    required this.expectedDate,
    required this.status,
  });

  factory PurchaseOrderModel.fromMap(Map<String, dynamic> m) =>
      PurchaseOrderModel(
        poId: m['poId'] ?? '',
        itemId: m['itemId'] ?? '',
        itemName: m['itemName'] ?? '',
        quantity: (m['quantity'] ?? 0).toDouble(),
        unit: m['unit'] ?? '',
        supplier: m['supplier'] ?? '',
        expectedDate:
            DateTime.tryParse(m['expectedDate'] ?? '') ?? DateTime.now(),
        status: m['status'] ?? 'pending',
      );
}
