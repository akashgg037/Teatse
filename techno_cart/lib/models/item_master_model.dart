class ItemMasterDocument {
  final String name;
  final String url;

  const ItemMasterDocument({required this.name, required this.url});

  factory ItemMasterDocument.fromMap(Map<String, dynamic> m) => ItemMasterDocument(
        name: m['name']?.toString() ?? '',
        url: m['url']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'url': url,
      };
}

class ItemMasterModel {
  final String id;
  final String name;
  final String itemCode;
  final String projectName;
  final String description;
  final String drawingNo;
  final String customerName;
  final String productName;
  final String grade;
  final String hrcRequirement;
  final String unit;
  final String hsn;
  final double rate;
  final double sellingPrice;
  final double stockQty;
  final double discount;
  final String discountType;
  final List<String> photos;
  final String photo;
  final List<ItemMasterDocument> documents;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ItemMasterModel({
    this.id = '',
    required this.name,
    this.itemCode = '',
    this.projectName = '',
    this.description = '',
    this.drawingNo = '',
    this.customerName = '',
    this.productName = '',
    this.grade = '',
    this.hrcRequirement = '',
    this.unit = 'PCS',
    this.hsn = '',
    this.rate = 0.0,
    this.sellingPrice = 0.0,
    this.stockQty = 0.0,
    this.discount = 0.0,
    this.discountType = '%',
    this.photos = const [],
    this.photo = '',
    this.documents = const [],
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  factory ItemMasterModel.fromMap(Map<String, dynamic> m) {
    final parsedPhotos = (m['photos'] as List? ?? []).map((p) => p.toString()).toList();
    final legacyPhoto = m['photo']?.toString() ?? '';
    return ItemMasterModel(
      id: m['_id']?.toString() ?? m['id']?.toString() ?? '',
      name: m['name']?.toString() ?? m['itemName']?.toString() ?? '',
      itemCode: m['itemCode']?.toString() ?? '',
      projectName: m['projectName']?.toString() ?? m['productName']?.toString() ?? '',
      description: m['description']?.toString() ?? '',
      drawingNo: m['drawingNo']?.toString() ?? '',
      customerName: m['customerName']?.toString() ?? '',
      productName: m['productName']?.toString() ?? '',
      grade: m['grade']?.toString() ?? '',
      hrcRequirement: m['hrcRequirement']?.toString() ?? '',
      unit: m['unit']?.toString() ?? 'PCS',
      hsn: m['hsn']?.toString() ?? '',
      rate: (m['totalRate'] is num && (m['totalRate'] as num) > 0)
          ? (m['totalRate'] as num).toDouble()
          : ((m['sellingPrice'] is num && (m['sellingPrice'] as num) > 0)
              ? (m['sellingPrice'] as num).toDouble()
              : (double.tryParse(m['sellingPrice']?.toString() ?? '0') ??
                  (double.tryParse(m['rate']?.toString() ?? '0') ?? 0.0))),
      sellingPrice: (m['sellingPrice'] is num)
          ? (m['sellingPrice'] as num).toDouble()
          : (double.tryParse(m['sellingPrice']?.toString() ?? '0') ?? 0.0),
      stockQty: (m['stockQty'] is num)
          ? (m['stockQty'] as num).toDouble()
          : (double.tryParse(m['stockQty']?.toString() ?? '0') ?? 0.0),
      discount: (m['discount'] is num)
          ? (m['discount'] as num).toDouble()
          : (double.tryParse(m['discount']?.toString() ?? '0') ?? 0.0),
      discountType: m['discountType']?.toString() ?? '%',
      photos: parsedPhotos,
      photo: legacyPhoto.isNotEmpty
          ? legacyPhoto
          : (parsedPhotos.isNotEmpty ? parsedPhotos.first : ''),
      documents: (m['documents'] as List? ?? [])
          .map((d) => ItemMasterDocument.fromMap(Map<String, dynamic>.from(d)))
          .toList(),
      notes: m['notes']?.toString() ?? '',
      createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'].toString()) : null,
      updatedAt: m['updatedAt'] != null ? DateTime.tryParse(m['updatedAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'itemCode': itemCode,
      'projectName': projectName,
      'description': description,
      'drawingNo': drawingNo,
      'customerName': customerName,
      'productName': productName,
      'grade': grade,
      'hrcRequirement': hrcRequirement,
      'unit': unit,
      'hsn': hsn,
      'rate': rate,
      'sellingPrice': sellingPrice,
      'stockQty': stockQty,
      'discount': discount,
      'discountType': discountType,
      'photos': photos,
      'photo': photo,
      'documents': documents.map((d) => d.toMap()).toList(),
      'notes': notes,
    };
  }
}
