class ToolModel {
  final String mongoId;   // MongoDB _id — needed for PUT / DELETE calls
  final String toolCode;
  final String name;
  final String type;
  final int qty;
  final String location;
  final String condition;
  final String status;

  const ToolModel({
    this.mongoId = '',
    required this.toolCode,
    required this.name,
    required this.type,
    required this.qty,
    required this.location,
    this.condition = 'Good',
    this.status = 'In Stock',
  });

  factory ToolModel.fromMap(Map<String, dynamic> m) => ToolModel(
        mongoId:   m['_id']?.toString() ?? '',
        toolCode:  m['code']     ?? m['toolCode'] ?? '',
        name:      m['name']     ?? '',
        type:      m['type']     ?? '',
        qty:       m['status'] == 'In Stock' ? 1 : 0,
        location:  m['location'] ?? '',
        condition: m['condition'] ?? 'Good',
        status:    m['status']    ?? 'In Stock',
      );

  Map<String, dynamic> toMap() => {
        'mongoId':   mongoId,
        'toolCode':  toolCode,
        'name':      name,
        'type':      type,
        'qty':       qty,
        'location':  location,
        'condition': condition,
        'status':    status,
      };

  ToolModel copyWith({
    String? mongoId,
    String? toolCode,
    String? name,
    String? type,
    int?    qty,
    String? location,
    String? condition,
    String? status,
  }) =>
      ToolModel(
        mongoId:   mongoId   ?? this.mongoId,
        toolCode:  toolCode  ?? this.toolCode,
        name:      name      ?? this.name,
        type:      type      ?? this.type,
        qty:       qty       ?? this.qty,
        location:  location  ?? this.location,
        condition: condition ?? this.condition,
        status:    status    ?? this.status,
      );
}

class ToolKitItemModel {
  final String toolId;
  final String toolCode;
  final String name;
  final int requiredQty;

  const ToolKitItemModel({
    required this.toolId,
    required this.toolCode,
    required this.name,
    this.requiredQty = 1,
  });

  factory ToolKitItemModel.fromMap(Map<String, dynamic> m) => ToolKitItemModel(
        toolId:      m['toolId']?.toString() ?? '',
        toolCode:    m['toolCode'] ?? '',
        name:        m['name'] ?? '',
        requiredQty: (m['requiredQty'] ?? 1).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'toolId':      toolId,
        'toolCode':    toolCode,
        'name':        name,
        'requiredQty': requiredQty,
      };
}

class ToolKitModel {
  final String mongoId;
  final String productId;
  final String productName;
  final List<ToolKitItemModel> tools;

  const ToolKitModel({
    this.mongoId = '',
    required this.productId,
    required this.productName,
    required this.tools,
  });

  factory ToolKitModel.fromMap(Map<String, dynamic> m) => ToolKitModel(
        mongoId:     m['_id']?.toString() ?? '',
        productId:   m['productId']?.toString() ?? '',
        productName: m['productName'] ?? '',
        tools: (m['tools'] as List? ?? [])
            .map((t) => ToolKitItemModel.fromMap(t as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toMap() => {
        'productId':   productId.isEmpty ? null : productId,
        'productName': productName,
        'tools':       tools.map((t) => t.toMap()).toList(),
      };
}
