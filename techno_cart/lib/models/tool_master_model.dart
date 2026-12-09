class ToolMasterModel {
  final String id;
  final String code;
  final String name;
  final String type;
  final String size;
  final String location;
  final int quantity;
  final int maintenanceQty;
  final int scrappedQty;
  final String condition; // 'Good', 'Damaged', 'Maintenance'
  final String status;    // 'In Stock', 'In Use', 'Retired'
  
  // New tracking fields
  final String? issuedTo;
  final DateTime? issueDate;
  final DateTime? expectedReturnDate;
  final DateTime? maintenanceDate;
  final DateTime? expectedCompletionDate;
  final DateTime? scrapDate;

  const ToolMasterModel({
    this.id = '',
    required this.code,
    required this.name,
    this.type = 'General',
    this.size = '',
    this.location = 'N/A',
    this.quantity = 1,
    this.maintenanceQty = 0,
    this.scrappedQty = 0,
    this.condition = 'Good',
    this.status = 'In Stock',
    this.issuedTo,
    this.issueDate,
    this.expectedReturnDate,
    this.maintenanceDate,
    this.expectedCompletionDate,
    this.scrapDate,
  });

  factory ToolMasterModel.fromMap(Map<String, dynamic> m) {
    return ToolMasterModel(
      id:        m['_id']?.toString() ?? m['id']?.toString() ?? '',
      code:      m['code']      ?? m['toolCode'] ?? '',
      name:      m['name']      ?? '',
      type:      m['type']      ?? 'General',
      size:      m['size']      ?? '',
      location:  m['location']  ?? 'N/A',
      quantity:  (m['quantity'] ?? m['qty'] ?? 1) as int,
      maintenanceQty: (m['maintenanceQty'] ?? 0) as int,
      scrappedQty: (m['scrappedQty'] ?? 0) as int,
      condition: m['condition'] ?? 'Good',
      status:    m['status']    ?? 'In Stock',
      issuedTo:  m['issuedTo'],
      issueDate: m['issueDate'] != null ? DateTime.tryParse(m['issueDate'].toString()) : null,
      expectedReturnDate: m['expectedReturnDate'] != null ? DateTime.tryParse(m['expectedReturnDate'].toString()) : null,
      maintenanceDate: m['maintenanceDate'] != null ? DateTime.tryParse(m['maintenanceDate'].toString()) : null,
      expectedCompletionDate: m['expectedCompletionDate'] != null ? DateTime.tryParse(m['expectedCompletionDate'].toString()) : null,
      scrapDate: m['scrapDate'] != null ? DateTime.tryParse(m['scrapDate'].toString()) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty) '_id': id,
      'code':      code,
      'name':      name,
      'type':      type,
      'size':      size,
      'location':  location,
      'quantity':  quantity,
      'maintenanceQty': maintenanceQty,
      'scrappedQty': scrappedQty,
      'condition': condition,
      'status':    status,
      if (issuedTo != null) 'issuedTo': issuedTo,
      if (issueDate != null) 'issueDate': issueDate!.toIso8601String(),
      if (expectedReturnDate != null) 'expectedReturnDate': expectedReturnDate!.toIso8601String(),
      if (maintenanceDate != null) 'maintenanceDate': maintenanceDate!.toIso8601String(),
      if (expectedCompletionDate != null) 'expectedCompletionDate': expectedCompletionDate!.toIso8601String(),
      if (scrapDate != null) 'scrapDate': scrapDate!.toIso8601String(),
    };
  }

  ToolMasterModel copyWith({
    String? id,
    String? code,
    String? name,
    String? type,
    String? size,
    String? location,
    int? quantity,
    int? maintenanceQty,
    int? scrappedQty,
    String? condition,
    String? status,
    String? issuedTo,
    DateTime? issueDate,
    DateTime? expectedReturnDate,
    DateTime? maintenanceDate,
    DateTime? expectedCompletionDate,
    DateTime? scrapDate,
  }) {
    return ToolMasterModel(
      id:        id        ?? this.id,
      code:      code      ?? this.code,
      name:      name      ?? this.name,
      type:      type      ?? this.type,
      size:      size      ?? this.size,
      location:  location  ?? this.location,
      quantity:  quantity  ?? this.quantity,
      maintenanceQty: maintenanceQty ?? this.maintenanceQty,
      scrappedQty: scrappedQty ?? this.scrappedQty,
      condition: condition ?? this.condition,
      status:    status    ?? this.status,
      issuedTo:  issuedTo  ?? this.issuedTo,
      issueDate: issueDate ?? this.issueDate,
      expectedReturnDate: expectedReturnDate ?? this.expectedReturnDate,
      maintenanceDate: maintenanceDate ?? this.maintenanceDate,
      expectedCompletionDate: expectedCompletionDate ?? this.expectedCompletionDate,
      scrapDate: scrapDate ?? this.scrapDate,
    );
  }
}
