class GradeMasterModel {
  final String id;
  final String name;
  final String description;

  const GradeMasterModel({
    required this.id,
    required this.name,
    this.description = '',
  });

  factory GradeMasterModel.fromMap(Map<String, dynamic> map) {
    return GradeMasterModel(
      id: map['_id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
    };
  }
}
