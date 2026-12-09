class ItemRequirementDocument {
  final String name;
  final String url;

  const ItemRequirementDocument({required this.name, required this.url});

  factory ItemRequirementDocument.fromMap(Map<String, dynamic> m) => ItemRequirementDocument(
        name: m['name']?.toString() ?? '',
        url: m['url']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'url': url,
      };
}

class ItemRawMaterialRequirement {
  final String materialId;
  final String materialName;
  final String grade;
  final String size;
  final String unit;
  final double quantityPerPiece;
  final double cutLength;
  final String unitOfMeasure;

  const ItemRawMaterialRequirement({
    this.materialId = '',
    required this.materialName,
    this.grade = '',
    this.size = '',
    this.unit = 'mm',
    this.quantityPerPiece = 1.0,
    this.cutLength = 0.0,
    this.unitOfMeasure = 'mm',
  });

  factory ItemRawMaterialRequirement.fromMap(Map<String, dynamic> m) {
    return ItemRawMaterialRequirement(
      materialId: m['materialId']?.toString() ?? '',
      materialName: m['materialName']?.toString() ?? '',
      grade: m['grade']?.toString() ?? '',
      size: m['size']?.toString() ?? '',
      unit: m['unit']?.toString() ?? 'mm',
      quantityPerPiece: (m['quantityPerPiece'] != null)
          ? (m['quantityPerPiece'] as num).toDouble()
          : 1.0,
      cutLength: (m['cutLength'] != null)
          ? (m['cutLength'] as num).toDouble()
          : 0.0,
      unitOfMeasure: m['unitOfMeasure']?.toString() ?? 'mm',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'materialId': materialId,
      'materialName': materialName,
      'grade': grade,
      'size': size,
      'unit': unit,
      'quantityPerPiece': quantityPerPiece,
      'cutLength': cutLength,
      'unitOfMeasure': unitOfMeasure,
    };
  }

  ItemRawMaterialRequirement copyWith({
    String? materialId,
    String? materialName,
    String? grade,
    String? size,
    String? unit,
    double? quantityPerPiece,
    double? cutLength,
    String? unitOfMeasure,
  }) {
    return ItemRawMaterialRequirement(
      materialId: materialId ?? this.materialId,
      materialName: materialName ?? this.materialName,
      grade: grade ?? this.grade,
      size: size ?? this.size,
      unit: unit ?? this.unit,
      quantityPerPiece: quantityPerPiece ?? this.quantityPerPiece,
      cutLength: cutLength ?? this.cutLength,
      unitOfMeasure: unitOfMeasure ?? this.unitOfMeasure,
    );
  }
}

class ItemMachineRequirement {
  final String machineCode;
  final String machineName;

  const ItemMachineRequirement({
    this.machineCode = '',
    required this.machineName,
  });

  factory ItemMachineRequirement.fromMap(Map<String, dynamic> m) {
    return ItemMachineRequirement(
      machineCode: m['machineCode']?.toString() ?? '',
      machineName: m['machineName']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'machineCode': machineCode,
      'machineName': machineName,
    };
  }

  ItemMachineRequirement copyWith({
    String? machineCode,
    String? machineName,
  }) {
    return ItemMachineRequirement(
      machineCode: machineCode ?? this.machineCode,
      machineName: machineName ?? this.machineName,
    );
  }
}

class ItemToolRequirement {
  final String toolCode;
  final String toolName;
  final String size;
  final int quantityRequired;
  final String sectionName;
  final String programFileName;

  const ItemToolRequirement({
    this.toolCode = '',
    required this.toolName,
    this.size = '',
    this.quantityRequired = 1,
    this.sectionName = '',
    this.programFileName = '',
  });

  factory ItemToolRequirement.fromMap(Map<String, dynamic> m) {
    return ItemToolRequirement(
      toolCode: m['toolCode']?.toString() ?? '',
      toolName: m['toolName']?.toString() ?? '',
      size: m['size']?.toString() ?? m['toolSize']?.toString() ?? '',
      quantityRequired: (m['quantityRequired'] != null)
          ? (m['quantityRequired'] as num).toInt()
          : 1,
      sectionName: m['sectionName']?.toString() ?? '',
      programFileName: m['programFileName']?.toString() ?? m['ncProgram']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'toolCode': toolCode,
      'toolName': toolName,
      'size': size,
      'quantityRequired': quantityRequired,
      'sectionName': sectionName,
      'programFileName': programFileName,
    };
  }

  ItemToolRequirement copyWith({
    String? toolCode,
    String? toolName,
    String? size,
    int? quantityRequired,
    String? sectionName,
    String? programFileName,
  }) {
    return ItemToolRequirement(
      toolCode: toolCode ?? this.toolCode,
      toolName: toolName ?? this.toolName,
      size: size ?? this.size,
      quantityRequired: quantityRequired ?? this.quantityRequired,
      sectionName: sectionName ?? this.sectionName,
      programFileName: programFileName ?? this.programFileName,
    );
  }
}

class ItemSetupRequirement {
  final int setupNumber;
  final String setupName;
  final String status; // 'pending', 'in_progress', 'completed'
  final DateTime? startTime;
  final DateTime? endTime;
  final int durationSeconds;
  final String? operatorName;
  final String? remarks;
  final int completedQty;
  final int rejectedQty;
  final String? rejectionReason;
  final bool isScrapped;
  final int reRequestedQty;
  final String reRequestStatus; // 'none', 'pending', 'approved', 'issued', 'rejected'
  final String? reRequestReason;
  final int extraRequestedQty;
  final String extraRequestStatus; // 'none', 'pending', 'approved', 'issued', 'rejected'
  final String? extraRequestReason;
  final double extraMaterialIssuedQty;
  final int actualSpareProducedQty;

  const ItemSetupRequirement({
    this.setupNumber = 1,
    required this.setupName,
    this.status = 'pending',
    this.startTime,
    this.endTime,
    this.durationSeconds = 0,
    this.operatorName,
    this.remarks,
    this.completedQty = 0,
    this.rejectedQty = 0,
    this.rejectionReason,
    this.isScrapped = false,
    this.reRequestedQty = 0,
    this.reRequestStatus = 'none',
    this.reRequestReason,
    this.extraRequestedQty = 0,
    this.extraRequestStatus = 'none',
    this.extraRequestReason,
    this.extraMaterialIssuedQty = 0.0,
    this.actualSpareProducedQty = 0,
  });

  bool get isRunning => status == 'in_progress' && startTime != null && endTime == null;
  bool get isCompleted => status == 'completed';
  bool get isWip => !isCompleted && !isRunning && (completedQty > 0 || (remarks != null && (remarks!.contains('WIP') || remarks!.contains('pcs done') || remarks!.contains('done by'))));
  bool get isPending => (status == 'pending' || (status == 'in_progress' && startTime == null)) && !isCompleted && !isWip;

  int get currentDurationSeconds {
    if (status == 'completed' || endTime != null) {
      if (durationSeconds > 0) return durationSeconds;
      if (startTime != null && endTime != null) {
        final elapsed = endTime!.difference(startTime!).inSeconds;
        return elapsed > 0 ? elapsed : 0;
      }
      return durationSeconds;
    }
    if (status == 'in_progress' && startTime != null && endTime == null) {
      final elapsed = DateTime.now().difference(startTime!).inSeconds;
      return durationSeconds + (elapsed > 0 ? elapsed : 0);
    }
    if (durationSeconds > 0) return durationSeconds;
    if (startTime != null && endTime != null) {
      final elapsed = endTime!.difference(startTime!).inSeconds;
      return elapsed > 0 ? elapsed : 0;
    }
    return durationSeconds;
  }

  String get formattedDuration {
    final totalSecs = currentDurationSeconds;
    final hours = totalSecs ~/ 3600;
    final minutes = (totalSecs % 3600) ~/ 60;
    final seconds = totalSecs % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  factory ItemSetupRequirement.fromMap(Map<String, dynamic> m) {
    DateTime? parseDate(dynamic v) {
      if (v == null) return null;
      if (v is DateTime) return v.toLocal();
      if (v is String && v.isNotEmpty) {
        final d = DateTime.tryParse(v);
        return d?.toLocal();
      }
      return null;
    }

    return ItemSetupRequirement(
      setupNumber: (m['setupNumber'] != null) ? (m['setupNumber'] as num).toInt() : 1,
      setupName: m['setupName']?.toString() ?? '',
      status: m['status']?.toString() ?? 'pending',
      startTime: parseDate(m['startTime']),
      endTime: parseDate(m['endTime']),
      durationSeconds: (m['durationSeconds'] != null) ? (m['durationSeconds'] as num).toInt() : 0,
      operatorName: m['operatorName']?.toString(),
      remarks: m['remarks']?.toString(),
      completedQty: (m['completedQty'] != null) ? (m['completedQty'] as num).toInt() : 0,
      rejectedQty: (m['rejectedQty'] != null) ? (m['rejectedQty'] as num).toInt() : 0,
      rejectionReason: m['rejectionReason']?.toString(),
      isScrapped: m['isScrapped'] == true,
      reRequestedQty: (m['reRequestedQty'] != null) ? (m['reRequestedQty'] as num).toInt() : 0,
      reRequestStatus: m['reRequestStatus']?.toString() ?? 'none',
      reRequestReason: m['reRequestReason']?.toString(),
      extraRequestedQty: (m['extraRequestedQty'] != null) ? (m['extraRequestedQty'] as num).toInt() : 0,
      extraRequestStatus: m['extraRequestStatus']?.toString() ?? 'none',
      extraRequestReason: m['extraRequestReason']?.toString(),
      extraMaterialIssuedQty: (m['extraMaterialIssuedQty'] != null) ? (m['extraMaterialIssuedQty'] as num).toDouble() : 0.0,
      actualSpareProducedQty: (m['actualSpareProducedQty'] != null) ? (m['actualSpareProducedQty'] as num).toInt() : 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'setupNumber': setupNumber,
      'setupName': setupName,
      'status': status,
      'startTime': startTime?.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'durationSeconds': durationSeconds,
      if (operatorName != null) 'operatorName': operatorName,
      if (remarks != null) 'remarks': remarks,
      'completedQty': completedQty,
      'rejectedQty': rejectedQty,
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      'isScrapped': isScrapped,
      'reRequestedQty': reRequestedQty,
      'reRequestStatus': reRequestStatus,
      if (reRequestReason != null) 'reRequestReason': reRequestReason,
      'extraRequestedQty': extraRequestedQty,
      'extraRequestStatus': extraRequestStatus,
      if (extraRequestReason != null) 'extraRequestReason': extraRequestReason,
      'extraMaterialIssuedQty': extraMaterialIssuedQty,
      'actualSpareProducedQty': actualSpareProducedQty,
    };
  }

  ItemSetupRequirement copyWith({
    int? setupNumber,
    String? setupName,
    String? status,
    DateTime? startTime,
    bool clearStartTime = false,
    DateTime? endTime,
    bool clearEndTime = false,
    int? durationSeconds,
    String? operatorName,
    String? remarks,
    int? completedQty,
    int? rejectedQty,
    String? rejectionReason,
    bool? isScrapped,
    int? reRequestedQty,
    String? reRequestStatus,
    String? reRequestReason,
    int? extraRequestedQty,
    String? extraRequestStatus,
    String? extraRequestReason,
    double? extraMaterialIssuedQty,
    int? actualSpareProducedQty,
  }) {
    return ItemSetupRequirement(
      setupNumber: setupNumber ?? this.setupNumber,
      setupName: setupName ?? this.setupName,
      status: status ?? this.status,
      startTime: clearStartTime ? null : (startTime ?? this.startTime),
      endTime: clearEndTime ? null : (endTime ?? this.endTime),
      durationSeconds: durationSeconds ?? this.durationSeconds,
      operatorName: operatorName ?? this.operatorName,
      remarks: remarks ?? this.remarks,
      completedQty: completedQty ?? this.completedQty,
      rejectedQty: rejectedQty ?? this.rejectedQty,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      isScrapped: isScrapped ?? this.isScrapped,
      reRequestedQty: reRequestedQty ?? this.reRequestedQty,
      reRequestStatus: reRequestStatus ?? this.reRequestStatus,
      reRequestReason: reRequestReason ?? this.reRequestReason,
      extraRequestedQty: extraRequestedQty ?? this.extraRequestedQty,
      extraRequestStatus: extraRequestStatus ?? this.extraRequestStatus,
      extraRequestReason: extraRequestReason ?? this.extraRequestReason,
      extraMaterialIssuedQty: extraMaterialIssuedQty ?? this.extraMaterialIssuedQty,
      actualSpareProducedQty: actualSpareProducedQty ?? this.actualSpareProducedQty,
    );
  }
}

class ItemRequirementModel {
  final String id;
  final String itemName;
  final String itemCode;
  final String projectName;
  final String description;
  final String hrcRequirement;
  final List<ItemRawMaterialRequirement> rawMaterials;
  final List<ItemMachineRequirement> machines;
  final List<ItemToolRequirement> tools;
  final List<ItemSetupRequirement> setups;
  final int runsPerPiece;
  final String programFileName;
  final List<String> photos;
  final String photo;
  final List<ItemRequirementDocument> documents;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ItemRequirementModel({
    this.id = '',
    required this.itemName,
    this.itemCode = '',
    this.projectName = '',
    this.description = '',
    this.hrcRequirement = '',
    this.rawMaterials = const [],
    this.machines = const [],
    this.tools = const [],
    this.setups = const [],
    this.runsPerPiece = 1,
    this.programFileName = '',
    this.photos = const [],
    this.photo = '',
    this.documents = const [],
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  factory ItemRequirementModel.fromMap(Map<String, dynamic> m) {
    final parsedPhotos = (m['photos'] as List? ?? []).map((p) => p.toString()).toList();
    final legacyPhoto = m['photo']?.toString() ?? '';
    return ItemRequirementModel(
      id: m['_id']?.toString() ?? m['id']?.toString() ?? '',
      itemName: m['itemName']?.toString() ?? '',
      itemCode: m['itemCode']?.toString() ?? '',
      projectName: m['projectName']?.toString() ?? '',
      description: m['description']?.toString() ?? '',
      hrcRequirement: m['hrcRequirement']?.toString() ?? '',
      rawMaterials: (m['rawMaterials'] as List? ?? [])
          .map((e) => ItemRawMaterialRequirement.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      machines: (m['machines'] as List? ?? [])
          .map((e) => ItemMachineRequirement.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      tools: (m['tools'] as List? ?? [])
          .map((e) => ItemToolRequirement.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      setups: (m['setups'] as List? ?? [])
          .map((e) => ItemSetupRequirement.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      runsPerPiece: (m['runsPerPiece'] != null)
          ? (m['runsPerPiece'] as num).toInt()
          : 1,
      programFileName: m['programFileName']?.toString() ?? '',
      photos: parsedPhotos,
      photo: legacyPhoto.isNotEmpty
          ? legacyPhoto
          : (parsedPhotos.isNotEmpty ? parsedPhotos.first : ''),
      documents: (m['documents'] as List? ?? [])
          .map((d) => ItemRequirementDocument.fromMap(Map<String, dynamic>.from(d as Map)))
          .toList(),
      notes: m['notes']?.toString() ?? '',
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
      'hrcRequirement': hrcRequirement,
      'rawMaterials': rawMaterials.map((e) => e.toMap()).toList(),
      'machines': machines.map((e) => e.toMap()).toList(),
      'tools': tools.map((e) => e.toMap()).toList(),
      'setups': setups.map((s) => s.toMap()).toList(),
      'runsPerPiece': runsPerPiece,
      'programFileName': programFileName,
      'photos': photos,
      'photo': photo.isNotEmpty ? photo : (photos.isNotEmpty ? photos.first : ''),
      'documents': documents.map((d) => d.toMap()).toList(),
      'notes': notes,
    };
  }

  ItemRequirementModel copyWith({
    String? id,
    String? itemName,
    String? itemCode,
    String? projectName,
    String? description,
    String? hrcRequirement,
    List<ItemRawMaterialRequirement>? rawMaterials,
    List<ItemMachineRequirement>? machines,
    List<ItemToolRequirement>? tools,
    List<ItemSetupRequirement>? setups,
    int? runsPerPiece,
    String? programFileName,
    List<String>? photos,
    String? photo,
    List<ItemRequirementDocument>? documents,
    String? notes,
  }) {
    return ItemRequirementModel(
      id: id ?? this.id,
      itemName: itemName ?? this.itemName,
      itemCode: itemCode ?? this.itemCode,
      description: description ?? this.description,
      hrcRequirement: hrcRequirement ?? this.hrcRequirement,
      rawMaterials: rawMaterials ?? this.rawMaterials,
      machines: machines ?? this.machines,
      tools: tools ?? this.tools,
      setups: setups ?? this.setups,
      runsPerPiece: runsPerPiece ?? this.runsPerPiece,
      programFileName: programFileName ?? this.programFileName,
      photos: photos ?? this.photos,
      photo: photo ?? this.photo,
      documents: documents ?? this.documents,
      notes: notes ?? this.notes,
    );
  }
}

class ToolBreakageRequest {
  final String id;
  final String toolCode;
  final String toolName;
  final int setupNumber;
  final String operatorName;
  final String machineName;
  final String reason;
  final int quantity;
  final DateTime requestedAt;
  final String status; // 'pending', 'issued', 'mounted'
  final String shift; // 'day' or 'night'
  final String? issuedBy;
  final DateTime? issuedAt;
  final String? notes;

  const ToolBreakageRequest({
    required this.id,
    this.toolCode = '',
    required this.toolName,
    this.setupNumber = 1,
    this.operatorName = '',
    this.machineName = '',
    this.reason = 'Insert Chipped',
    this.quantity = 1,
    required this.requestedAt,
    this.status = 'pending',
    this.shift = 'day',
    this.issuedBy,
    this.issuedAt,
    this.notes,
  });

  factory ToolBreakageRequest.fromMap(Map<String, dynamic> m) {
    return ToolBreakageRequest(
      id: m['id']?.toString() ?? m['_id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      toolCode: m['toolCode']?.toString() ?? '',
      toolName: m['toolName']?.toString() ?? '',
      setupNumber: (m['setupNumber'] != null) ? (m['setupNumber'] as num).toInt() : 1,
      operatorName: m['operatorName']?.toString() ?? '',
      machineName: m['machineName']?.toString() ?? '',
      reason: m['reason']?.toString() ?? 'Insert Chipped',
      quantity: (m['quantity'] != null) ? (m['quantity'] as num).toInt() : 1,
      requestedAt: m['requestedAt'] != null
          ? (m['requestedAt'] is DateTime
              ? (m['requestedAt'] as DateTime).toLocal()
              : (DateTime.tryParse(m['requestedAt'].toString()) ?? DateTime.now()).toLocal())
          : DateTime.now(),
      status: m['status']?.toString() ?? 'pending',
      shift: m['shift']?.toString() ?? 'day',
      issuedBy: m['issuedBy']?.toString(),
      issuedAt: m['issuedAt'] != null
          ? (m['issuedAt'] is DateTime
              ? (m['issuedAt'] as DateTime).toLocal()
              : DateTime.tryParse(m['issuedAt'].toString())?.toLocal())
          : null,
      notes: m['notes']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'toolCode': toolCode,
      'toolName': toolName,
      'setupNumber': setupNumber,
      'operatorName': operatorName,
      'machineName': machineName,
      'reason': reason,
      'quantity': quantity,
      'requestedAt': requestedAt.toIso8601String(),
      'status': status,
      'shift': shift,
      if (issuedBy != null) 'issuedBy': issuedBy,
      if (issuedAt != null) 'issuedAt': issuedAt!.toIso8601String(),
      if (notes != null) 'notes': notes,
    };
  }

  ToolBreakageRequest copyWith({
    String? id,
    String? toolCode,
    String? toolName,
    int? setupNumber,
    String? operatorName,
    String? machineName,
    String? reason,
    int? quantity,
    DateTime? requestedAt,
    String? status,
    String? shift,
    String? issuedBy,
    DateTime? issuedAt,
    String? notes,
  }) {
    return ToolBreakageRequest(
      id: id ?? this.id,
      toolCode: toolCode ?? this.toolCode,
      toolName: toolName ?? this.toolName,
      setupNumber: setupNumber ?? this.setupNumber,
      operatorName: operatorName ?? this.operatorName,
      machineName: machineName ?? this.machineName,
      reason: reason ?? this.reason,
      quantity: quantity ?? this.quantity,
      requestedAt: requestedAt ?? this.requestedAt,
      status: status ?? this.status,
      shift: shift ?? this.shift,
      issuedBy: issuedBy ?? this.issuedBy,
      issuedAt: issuedAt ?? this.issuedAt,
      notes: notes ?? this.notes,
    );
  }
}
