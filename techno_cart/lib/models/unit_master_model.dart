class UnitMasterModel {
  final String id;
  final String name;
  final String description;
  final bool isDefault;

  const UnitMasterModel({
    required this.id,
    required this.name,
    this.description = '',
    this.isDefault = false,
  });

  factory UnitMasterModel.fromMap(Map<String, dynamic> map) {
    return UnitMasterModel(
      id: map['_id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      isDefault: map['isDefault'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'isDefault': isDefault,
    };
  }
}
