class MachineModel {
  final String id;
  final String code;
  final String name;
  final String type;
  final String serialNumber;
  final String location;
  final String capacity;
  final String status; // 'Available', 'In Use', 'Maintenance', 'Inactive'
  final String notes;

  const MachineModel({
    this.id = '',
    required this.code,
    required this.name,
    this.type = 'General',
    this.serialNumber = '',
    this.location = 'Factory Floor',
    this.capacity = '',
    this.status = 'Available',
    this.notes = '',
  });

  factory MachineModel.fromMap(Map<String, dynamic> m) {
    return MachineModel(
      id:           m['_id']?.toString() ?? m['id']?.toString() ?? '',
      code:         m['code']         ?? '',
      name:         m['name']         ?? '',
      type:         m['type']         ?? 'General',
      serialNumber: m['serialNumber'] ?? '',
      location:     m['location']     ?? 'Factory Floor',
      capacity:     m['capacity']     ?? '',
      status:       m['status']       ?? 'Available',
      notes:        m['notes']        ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty) '_id': id,
      'code':         code,
      'name':         name,
      'type':         type,
      'serialNumber': serialNumber,
      'location':     location,
      'capacity':     capacity,
      'status':       status,
      'notes':        notes,
    };
  }

  MachineModel copyWith({
    String? id,
    String? code,
    String? name,
    String? type,
    String? serialNumber,
    String? location,
    String? capacity,
    String? status,
    String? notes,
  }) {
    return MachineModel(
      id:           id           ?? this.id,
      code:         code         ?? this.code,
      name:         name         ?? this.name,
      type:         type         ?? this.type,
      serialNumber: serialNumber ?? this.serialNumber,
      location:     location     ?? this.location,
      capacity:     capacity     ?? this.capacity,
      status:       status       ?? this.status,
      notes:        notes        ?? this.notes,
    );
  }
}
