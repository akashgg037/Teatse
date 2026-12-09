class ProductionItemDocument {
  final String name;
  final String url;

  const ProductionItemDocument({required this.name, required this.url});

  factory ProductionItemDocument.fromMap(Map<String, dynamic> m) => ProductionItemDocument(
        name: m['name']?.toString() ?? '',
        url: m['url']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'url': url,
      };
}

class StockHistoryEntry {
  final DateTime date;
  final double changeQty;
  final double finalQty;
  final String type; // 'ADD', 'DEDUCT', 'SET', 'INITIAL', 'SALE', 'PRODUCTION'
  final String reason;
  final String updatedBy;

  const StockHistoryEntry({
    required this.date,
    required this.changeQty,
    required this.finalQty,
    this.type = 'SET',
    this.reason = '',
    this.updatedBy = 'Admin',
  });

  factory StockHistoryEntry.fromMap(Map<String, dynamic> m) => StockHistoryEntry(
        date: m['date'] != null ? DateTime.tryParse(m['date'].toString()) ?? DateTime.now() : DateTime.now(),
        changeQty: (m['changeQty'] is num) ? (m['changeQty'] as num).toDouble() : (double.tryParse(m['changeQty']?.toString() ?? '0') ?? 0),
        finalQty: (m['finalQty'] is num) ? (m['finalQty'] as num).toDouble() : (double.tryParse(m['finalQty']?.toString() ?? '0') ?? 0),
        type: m['type']?.toString() ?? 'SET',
        reason: m['reason']?.toString() ?? '',
        updatedBy: m['updatedBy']?.toString() ?? 'Admin',
      );

  Map<String, dynamic> toMap() => {
        'date': date.toIso8601String(),
        'changeQty': changeQty,
        'finalQty': finalQty,
        'type': type,
        'reason': reason,
        'updatedBy': updatedBy,
      };
}

class ProductionItemModel {
  final String id;
  final String itemName;
  final String itemCode;
  final String projectName;
  final String description;
  final String drawingNo;
  final String grade;
  final String unit;
  final String hsn;
  final double sellingPrice;
  final double discount;
  final String discountType;
  final String gstType; // 'without_gst', 'with_gst'
  final double gstRate; // e.g. 18.0
  final double totalRate; // total rate per piece after discount and gst
  final double stockQty;
  final double spareStockQty;
  final List<String> photos;
  final String photo;
  final List<ProductionItemDocument> documents;
  final String notes;
  final List<StockHistoryEntry> stockHistory;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ProductionItemModel({
    this.id = '',
    required this.itemName,
    this.itemCode = '',
    this.projectName = '',
    this.description = '',
    this.drawingNo = '',
    this.grade = '',
    this.unit = 'PCS',
    this.hsn = '',
    this.sellingPrice = 0.0,
    this.discount = 0.0,
    this.discountType = '%',
    this.gstType = 'without_gst',
    this.gstRate = 18.0,
    this.totalRate = 0.0,
    this.stockQty = 0.0,
    this.spareStockQty = 0.0,
    this.photos = const [],
    this.photo = '',
    this.documents = const [],
    this.notes = '',
    this.stockHistory = const [],
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  String get effectiveDrawingNo => drawingNo.trim();

  // Calculate final rate dynamically if totalRate is 0
  double get effectiveTotalRate {
    if (totalRate > 0) return totalRate;
    double base = sellingPrice;
    if (discountType == '%') {
      base -= (base * (discount / 100));
    } else {
      base -= discount;
    }
    if (base < 0) base = 0;
    if (gstType == 'with_gst') {
      base += (base * (gstRate / 100));
    }
    return double.parse(base.toStringAsFixed(2));
  }

  bool get isLowStock => stockQty > 0 && stockQty <= 5;
  bool get isOutOfStock => stockQty <= 0;
  bool get isInStock => stockQty > 0;

  // Compatibility getter
  double get rate => sellingPrice;

  factory ProductionItemModel.fromMap(Map<String, dynamic> m) {
    final parsedPhotos = (m['photos'] as List? ?? []).map((p) => p.toString()).toList();
    final legacyPhoto = m['photo']?.toString() ?? '';
    final parsedDocs = (m['documents'] as List? ?? [])
        .map((d) => ProductionItemDocument.fromMap(Map<String, dynamic>.from(d)))
        .toList();
    final rawDrawingNo = m['drawingNo']?.toString() ?? '';

    final rawProj = m['projectName']?.toString() ?? m['productName']?.toString() ?? '';
    final rawDesc = m['description']?.toString() ?? '';
    final resolvedProject = rawProj.isNotEmpty ? rawProj : rawDesc;

    return ProductionItemModel(
      id: m['_id']?.toString() ?? m['id']?.toString() ?? '',
      itemName: m['itemName']?.toString() ?? m['name']?.toString() ?? '',
      itemCode: m['itemCode']?.toString() ?? '',
      projectName: resolvedProject,
      description: rawDesc.isNotEmpty ? rawDesc : resolvedProject,
      drawingNo: rawDrawingNo.trim(),
      grade: m['grade']?.toString() ?? '',
      unit: m['unit']?.toString() ?? 'PCS',
      hsn: m['hsn']?.toString() ?? '',
      sellingPrice: (m['sellingPrice'] is num)
          ? (m['sellingPrice'] as num).toDouble()
          : (double.tryParse(m['sellingPrice']?.toString() ?? '0') ??
              (double.tryParse(m['rate']?.toString() ?? '0') ?? 0.0)),
      discount: (m['discount'] is num)
          ? (m['discount'] as num).toDouble()
          : (double.tryParse(m['discount']?.toString() ?? '0') ?? 0.0),
      discountType: m['discountType']?.toString() ?? '%',
      gstType: m['gstType']?.toString() ?? 'without_gst',
      gstRate: (m['gstRate'] is num)
          ? (m['gstRate'] as num).toDouble()
          : (double.tryParse(m['gstRate']?.toString() ?? '18') ?? 18.0),
      totalRate: (m['totalRate'] is num)
          ? (m['totalRate'] as num).toDouble()
          : (double.tryParse(m['totalRate']?.toString() ?? '0') ?? 0.0),
      stockQty: (m['stockQty'] is num)
          ? (m['stockQty'] as num).toDouble()
          : (double.tryParse(m['stockQty']?.toString() ?? '0') ?? 0.0),
      spareStockQty: (m['spareStockQty'] is num)
          ? (m['spareStockQty'] as num).toDouble()
          : (double.tryParse(m['spareStockQty']?.toString() ?? '0') ?? 0.0),
      photos: parsedPhotos,
      photo: legacyPhoto.isNotEmpty ? legacyPhoto : (parsedPhotos.isNotEmpty ? parsedPhotos.first : ''),
      documents: (m['documents'] as List? ?? [])
          .map((d) => ProductionItemDocument.fromMap(Map<String, dynamic>.from(d)))
          .toList(),
      notes: m['notes']?.toString() ?? '',
      stockHistory: (m['stockHistory'] as List? ?? [])
          .map((s) => StockHistoryEntry.fromMap(Map<String, dynamic>.from(s)))
          .toList(),
      isActive: m['isActive'] != false,
      createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'].toString()) : null,
      updatedAt: m['updatedAt'] != null ? DateTime.tryParse(m['updatedAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'itemName': itemName,
      'itemCode': itemCode,
      'projectName': projectName,
      'description': description,
      'drawingNo': drawingNo,
      'grade': grade,
      'unit': unit,
      'hsn': hsn,
      'sellingPrice': sellingPrice,
      'discount': discount,
      'discountType': discountType,
      'gstType': gstType,
      'gstRate': gstRate,
      'totalRate': totalRate > 0 ? totalRate : effectiveTotalRate,
      'stockQty': stockQty,
      'spareStockQty': spareStockQty,
      'photos': photos,
      'photo': photo,
      'documents': documents.map((d) => d.toMap()).toList(),
      'notes': notes,
      'isActive': isActive,
    };
  }

  ProductionItemModel copyWith({
    String? id,
    String? itemName,
    String? itemCode,
    String? projectName,
    String? description,
    String? drawingNo,
    String? grade,
    String? unit,
    String? hsn,
    double? sellingPrice,
    double? discount,
    String? discountType,
    String? gstType,
    double? gstRate,
    double? totalRate,
    double? stockQty,
    double? spareStockQty,
    List<String>? photos,
    String? photo,
    List<ProductionItemDocument>? documents,
    String? notes,
    List<StockHistoryEntry>? stockHistory,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProductionItemModel(
      id: id ?? this.id,
      itemName: itemName ?? this.itemName,
      itemCode: itemCode ?? this.itemCode,
      projectName: projectName ?? this.projectName,
      description: description ?? this.description,
      drawingNo: drawingNo ?? this.drawingNo,
      grade: grade ?? this.grade,
      unit: unit ?? this.unit,
      hsn: hsn ?? this.hsn,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      discount: discount ?? this.discount,
      discountType: discountType ?? this.discountType,
      gstType: gstType ?? this.gstType,
      gstRate: gstRate ?? this.gstRate,
      totalRate: totalRate ?? this.totalRate,
      stockQty: stockQty ?? this.stockQty,
      spareStockQty: spareStockQty ?? this.spareStockQty,
      photos: photos ?? this.photos,
      photo: photo ?? this.photo,
      documents: documents ?? this.documents,
      notes: notes ?? this.notes,
      stockHistory: stockHistory ?? this.stockHistory,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
