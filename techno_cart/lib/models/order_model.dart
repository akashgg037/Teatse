import 'dart:convert';
import 'item_requirement_model.dart';

class OrderItemModel {
  String name;
  double rate;
  int quantity;
  double amount;
  String materialRequired;
  String hrcRequirement;

  int? nos;
  double? feet;
  double? meter;

  // Production tracking per line item
  final String? assignedMachine;
  final String? assignedOperator;
  final String productionStatus; // 'pending' | 'slip_printed' | 'shop_floor' | 'wip' | 'qc' | 'qc_passed' | 'dispatched'
  final bool isHandoverPending;
  final String handoverStatus;
  final String? programFileName;

  // Sub-stages checkmarks
  final bool programmingDone;
  final bool cncDone;
  final bool millingDone;
  final bool turningDone;
  final bool drillingDone;
  final bool finishingDone;

  // Raw Material & Tool Kit issue details
  final String? issuedMaterialName;
  final double? issuedMaterialQty;
  final String? issuedToolKitName;
  final int? issuedToolQty;
  final String? rawMaterialApprovedBy;
  final String? toolKitApprovedBy;

  final int producedQty;
  final int rejectedQty;
  final int spareQuantity;
  final int spareProducedQty;
  final int spareInStockQty;

  int get totalPlannedQty => quantity + spareQuantity;

  List<String> componentPhotos;
  String? componentPhoto;
  List<Map<String, String>>? componentDocuments;
  String? productId;
  String? componentId;
  String? productName;

  final List<ItemSetupRequirement> setups;
  final List<ToolBreakageRequest> toolRequests;

  OrderItemModel({
    required this.name,
    required this.rate,
    required this.quantity,
    required this.amount,
    this.materialRequired = '',
    this.hrcRequirement = '',
    this.nos,
    this.feet,
    this.meter,
    this.assignedMachine,
    this.assignedOperator,
    this.productionStatus = 'pending',
    this.isHandoverPending = false,
    this.handoverStatus = 'none',
    this.programFileName,
    this.programmingDone = false,
    this.cncDone = false,
    this.millingDone = false,
    this.turningDone = false,
    this.drillingDone = false,
    this.finishingDone = false,
    this.issuedMaterialName,
    this.issuedMaterialQty,
    this.issuedToolKitName,
    this.issuedToolQty,
    this.rawMaterialApprovedBy,
    this.toolKitApprovedBy,
    this.producedQty = 0,
    this.rejectedQty = 0,
    this.spareQuantity = 0,
    this.spareProducedQty = 0,
    this.spareInStockQty = 0,
    List<String>? componentPhotos,
    this.componentPhoto = '',
    List<Map<String, String>>? componentDocuments,
    this.productId = '',
    this.componentId = '',
    this.productName = '',
    List<ItemSetupRequirement>? setups,
    List<ToolBreakageRequest>? toolRequests,
  }) : this.componentPhotos = componentPhotos ?? [],
       this.componentDocuments = componentDocuments ?? [],
       this.setups = setups ?? [],
       this.toolRequests = toolRequests ?? [];

  OrderItemModel copyWith({
    String? name,
    double? rate,
    int? quantity,
    double? amount,
    String? materialRequired,
    String? hrcRequirement,
    List<String>? componentPhotos,
    String? componentPhoto,
    List<Map<String, String>>? componentDocuments,
    String? productId,
    String? componentId,
    String? productName,
    String? assignedMachine,
    String? assignedOperator,
    String? productionStatus,
    bool? isHandoverPending,
    String? handoverStatus,
    String? programFileName,
    bool? programmingDone,
    bool? cncDone,
    bool? millingDone,
    bool? turningDone,
    bool? drillingDone,
    bool? finishingDone,
    String? issuedMaterialName,
    double? issuedMaterialQty,
    String? issuedToolKitName,
    int? issuedToolQty,
    String? rawMaterialApprovedBy,
    String? toolKitApprovedBy,
    int? producedQty,
    int? rejectedQty,
    int? spareQuantity,
    int? spareProducedQty,
    int? spareInStockQty,
    List<ItemSetupRequirement>? setups,
    List<ToolBreakageRequest>? toolRequests,
  }) =>
      OrderItemModel(
        name: name ?? this.name,
        rate: rate ?? this.rate,
        quantity: quantity ?? this.quantity,
        amount: amount ?? this.amount,
        materialRequired: materialRequired ?? this.materialRequired,
        hrcRequirement: hrcRequirement ?? this.hrcRequirement,
        nos: nos,
        feet: feet,
        meter: meter,
        assignedMachine: assignedMachine ?? this.assignedMachine,
        assignedOperator: assignedOperator ?? this.assignedOperator,
        productionStatus: productionStatus ?? this.productionStatus,
        isHandoverPending: isHandoverPending ?? this.isHandoverPending,
        handoverStatus: handoverStatus ?? this.handoverStatus,
        programFileName: programFileName ?? this.programFileName,
        programmingDone: programmingDone ?? this.programmingDone,
        cncDone: cncDone ?? this.cncDone,
        millingDone: millingDone ?? this.millingDone,
        turningDone: turningDone ?? this.turningDone,
        drillingDone: drillingDone ?? this.drillingDone,
        finishingDone: finishingDone ?? this.finishingDone,
        issuedMaterialName: issuedMaterialName ?? this.issuedMaterialName,
        issuedMaterialQty: issuedMaterialQty ?? this.issuedMaterialQty,
        issuedToolKitName: issuedToolKitName ?? this.issuedToolKitName,
        issuedToolQty: issuedToolQty ?? this.issuedToolQty,
        rawMaterialApprovedBy: rawMaterialApprovedBy ?? this.rawMaterialApprovedBy,
        toolKitApprovedBy: toolKitApprovedBy ?? this.toolKitApprovedBy,
        producedQty: producedQty ?? this.producedQty,
        rejectedQty: rejectedQty ?? this.rejectedQty,
        spareQuantity: spareQuantity ?? this.spareQuantity,
        spareProducedQty: spareProducedQty ?? this.spareProducedQty,
        spareInStockQty: spareInStockQty ?? this.spareInStockQty,
        componentPhotos: componentPhotos ?? this.componentPhotos,
        componentPhoto: componentPhoto ?? this.componentPhoto,
        componentDocuments: componentDocuments ?? this.componentDocuments,
        productId: productId ?? this.productId,
        componentId: componentId ?? this.componentId,
        productName: productName ?? this.productName,
        setups: setups ?? this.setups,
        toolRequests: toolRequests ?? this.toolRequests,
      );

  factory OrderItemModel.fromMap(Map<String, dynamic> m) {
    final parsedQty = m['quantity'] != null
        ? (m['quantity']).toInt()
        : (m['qty'] != null
            ? (m['qty']).toInt()
            : (m['nos'] != null ? (m['nos']).toInt() : 0));
    final parsedRate = (m['rate'] ?? 0).toDouble();

    return OrderItemModel(
      name: m['name'] ?? '',
      rate: parsedRate,
      quantity: parsedQty,
      amount: (m['amount'] ?? 0).toDouble() > 0
          ? (m['amount'] ?? 0).toDouble()
          : (parsedRate * parsedQty),
      materialRequired: m['materialRequired'] ?? m['grade'] ?? '',
      hrcRequirement: m['hrcRequirement'] ?? '',
      nos: m['nos'] != null ? (m['nos']).toInt() : null,
      feet: m['feet'] != null ? (m['feet']).toDouble() : null,
      meter: m['meter'] != null ? (m['meter']).toDouble() : null,
      assignedMachine: m['assignedMachine'],
      assignedOperator: m['assignedOperator'],
      productionStatus: m['productionStatus'] ?? 'pending',
      isHandoverPending: m['isHandoverPending'] ?? false,
      handoverStatus: m['handoverStatus'] ?? 'none',
      programFileName: m['programFileName'],
      programmingDone: m['programmingDone'] ?? false,
      cncDone: m['cncDone'] ?? false,
      millingDone: m['millingDone'] ?? false,
      turningDone: m['turningDone'] ?? false,
      drillingDone: m['drillingDone'] ?? false,
      finishingDone: m['finishingDone'] ?? false,
      issuedMaterialName: m['issuedMaterialName'] ?? m['selectedMaterialName'],
      issuedMaterialQty: (m['issuedMaterialQty'] ?? m['materialIssueQty'] ?? 0.0).toDouble(),
      issuedToolKitName: m['issuedToolKitName'] ?? m['selectedToolKitName'],
      issuedToolQty: (m['issuedToolQty'] ?? m['toolIssueQty'] ?? 0).toInt(),
      rawMaterialApprovedBy: m['rawMaterialApprovedBy']?.toString(),
      toolKitApprovedBy: m['toolKitApprovedBy']?.toString(),
      producedQty: (m['producedQty'] ?? 0).toInt(),
      rejectedQty: (m['rejectedQty'] ?? 0).toInt(),
      spareQuantity: (m['spareQuantity'] ?? m['spareQty'] ?? 0).toInt(),
      spareProducedQty: (m['spareProducedQty'] ?? m['spareProduced'] ?? 0).toInt(),
      spareInStockQty: (m['spareInStockQty'] ?? m['spareInStock'] ?? 0).toInt(),
      componentPhotos: (m['componentPhotos'] as List? ?? [])
          .map((p) => p.toString())
          .toList().isNotEmpty
              ? (m['componentPhotos'] as List).map((p) => p.toString()).toList()
              : (m['componentPhoto'] != null && m['componentPhoto'].toString().isNotEmpty
                  ? [m['componentPhoto'].toString()]
                  : <String>[]),
      componentPhoto: m['componentPhoto'] ?? ((m['componentPhotos'] as List? ?? []).isNotEmpty ? (m['componentPhotos'] as List).first.toString() : ''),
      componentDocuments: (m['componentDocuments'] as List? ?? [])
          .map((d) => Map<String, String>.from(d as Map))
          .toList(),
      productId: m['productId'] ?? '',
      componentId: m['componentId'] ?? '',
      productName: m['productName'] ?? '',
      setups: (m['setups'] as List? ?? [])
          .map((s) => ItemSetupRequirement.fromMap(s as Map<String, dynamic>))
          .toList(),
      toolRequests: (m['toolRequests'] as List? ?? [])
          .map((tr) => ToolBreakageRequest.fromMap(tr as Map<String, dynamic>))
          .toList(),
    );
  }
 
  Map<String, dynamic> toMap() => {
        'name': name,
        'rate': rate,
        'quantity': quantity,
        'amount': amount,
        'materialRequired': materialRequired,
        'hrcRequirement': hrcRequirement,
        'nos': nos,
        'feet': feet,
        'meter': meter,
        'assignedMachine': assignedMachine,
        'assignedOperator': assignedOperator,
        'productionStatus': productionStatus,
        'isHandoverPending': isHandoverPending,
        'handoverStatus': handoverStatus,
        'programFileName': programFileName,
        'programmingDone': programmingDone,
        'cncDone': cncDone,
        'millingDone': millingDone,
        'turningDone': turningDone,
        'drillingDone': drillingDone,
        'finishingDone': finishingDone,
        'issuedMaterialName': issuedMaterialName,
        'issuedMaterialQty': issuedMaterialQty,
        'issuedToolKitName': issuedToolKitName,
        'issuedToolQty': issuedToolQty,
        'rawMaterialApprovedBy': rawMaterialApprovedBy,
        'toolKitApprovedBy': toolKitApprovedBy,
        'producedQty': producedQty,
        'rejectedQty': rejectedQty,
        'spareQuantity': spareQuantity,
        'spareProducedQty': spareProducedQty,
        'spareInStockQty': spareInStockQty,
        'componentPhotos': componentPhotos,
        'componentPhoto': componentPhoto != null && componentPhoto!.isNotEmpty
            ? componentPhoto
            : (componentPhotos.isNotEmpty ? componentPhotos.first : ''),
        'componentDocuments': componentDocuments,
        'productId': productId,
        'componentId': componentId,
        'productName': productName,
        'setups': setups.map((s) => s.toMap()).toList(),
        'toolRequests': toolRequests.map((tr) => tr.toMap()).toList(),
      };

  List<Map<String, dynamic>> getIssuedTools() {
    List<Map<String, dynamic>> result = [];
    if (issuedToolKitName != null && issuedToolKitName!.trim().isNotEmpty) {
      final trimmed = issuedToolKitName!.trim();
      if (trimmed == '[]' || trimmed == 'null' || trimmed.isEmpty) {
        // Empty tool kit - do not create dummy '[]' items
      } else {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            result = decoded.map((t) => Map<String, dynamic>.from(t as Map)).toList();
          }
        } catch (_) {}

        if (result.isEmpty && trimmed.startsWith('[')) {
          final regex = RegExp(r'\[([^\]]+)\]\s*([^,\[]+)');
          final matches = regex.allMatches(trimmed);
          if (matches.isNotEmpty) {
            for (final m in matches) {
              final code = m.group(1)?.trim() ?? '';
              final name = m.group(2)?.trim() ?? '';
              if (code.isNotEmpty || name.isNotEmpty) {
                result.add({
                  'code': code.isNotEmpty ? code : 'TL',
                  'name': name.isNotEmpty ? name : 'Tool Item',
                  'qty': 1,
                  'condition': 'Good',
                });
              }
            }
          }
        }

        if (result.isEmpty && !trimmed.startsWith('[')) {
          result = [
            {
              'code': trimmed,
              'name': trimmed,
              'qty': issuedToolQty ?? 1,
              'condition': 'Good'
            }
          ];
        }
      }
    }

    // Automatically merge issued and mounted replacement tools from toolRequests
    for (final tr in toolRequests) {
      if (tr.status == 'issued' || tr.status == 'mounted') {
        final alreadyPresent = result.any((t) => t['requestId']?.toString() == tr.id);

        if (!alreadyPresent) {
          result.add({
            'code': tr.toolCode.isNotEmpty ? tr.toolCode : 'TL-R',
            'name': tr.toolName.isNotEmpty ? '${tr.toolName} (Replacement)' : 'Replacement Tool',
            'qty': tr.quantity > 0 ? tr.quantity : 1,
            'condition': 'Good',
            'isReplacement': true,
            'requestId': tr.id,
            'status': tr.status,
            'reason': tr.reason,
            'setupNumber': tr.setupNumber,
          });
        }
      }
    }

    return result;
  }
}

class OrderHistoryLogModel {
  final String status;
  final String updatedBy;
  final DateTime timestamp;
  final String remarks;

  OrderHistoryLogModel({
    required this.status,
    required this.updatedBy,
    required this.timestamp,
    required this.remarks,
  });

  factory OrderHistoryLogModel.fromMap(Map<String, dynamic> m) {
    return OrderHistoryLogModel(
      status: m['status'] ?? '',
      updatedBy: m['updatedBy'] ?? 'System',
      timestamp: DateTime.tryParse(m['timestamp']?.toString() ?? '') ?? DateTime.now(),
      remarks: m['remarks'] ?? '',
    );
  }
}

class OrderHistoryModel {
  final String id;
  final String orderId;
  final String customerName;
  final List<OrderItemModel> items;
  final double totalAmount;
  final String status;
  final DateTime orderDate;
  final DateTime? completionDate;
  final double? turnaroundTimeDays;
  final List<OrderHistoryLogModel> historyLogs;
  final String? attachmentName;

  OrderHistoryModel({
    required this.id,
    required this.orderId,
    required this.customerName,
    required this.items,
    required this.totalAmount,
    required this.status,
    required this.orderDate,
    this.completionDate,
    this.turnaroundTimeDays,
    required this.historyLogs,
    this.attachmentName,
  });

  factory OrderHistoryModel.fromMap(Map<String, dynamic> m) {
    return OrderHistoryModel(
      id: m['_id'] ?? '',
      orderId: m['orderId'] ?? '',
      customerName: m['customerName'] ?? '',
      items: (m['items'] as List?)?.map((i) => OrderItemModel.fromMap(Map<String, dynamic>.from(i))).toList() ?? [],
      totalAmount: (m['totalAmount'] ?? 0.0).toDouble(),
      status: m['status'] ?? '',
      orderDate: DateTime.tryParse(m['orderDate']?.toString() ?? '') ?? DateTime.now(),
      completionDate: m['completionDate'] != null ? DateTime.tryParse(m['completionDate'].toString()) : null,
      turnaroundTimeDays: m['turnaroundTimeDays'] != null ? (m['turnaroundTimeDays']).toDouble() : null,
      historyLogs: (m['historyLogs'] as List?)?.map((i) => OrderHistoryLogModel.fromMap(Map<String, dynamic>.from(i))).toList() ?? [],
      attachmentName: m['attachmentName'],
    );
  }
}

class OrderModel {
  final String orderId;
  final String customerId;
  final String customerName;
  final String? contactPerson;
  final String? customerMobile;
  final String? customerEmail;
  final String? customerGSTIN;
  final String? customerAddress;
  final String productName;
  final int quantity;
  final DateTime orderDate;
  final DateTime deliveryDate;
  final String status; // pending | in_production | quality_check | packing | dispatched | closed
  final int currentStep; // 1–24
  final String? remarks;

  // New fields from Purchase Order document
  final String? poNumber;
  final DateTime? poDate;
  final String? projectName;
  final List<OrderItemModel> items;
  final double subTotal;
  final double gst;
  final double totalAmount;
  final String? modeOfDispatch;
  final String? paymentTerms;
  final String? deliveryTerms;
  final String? attachmentName;

  // Single product issue details
  final String? issuedMaterialName;
  final double? issuedMaterialQty;
  final String? issuedToolKitName;
  final int? issuedToolQty;
  final String? rawMaterialApprovedBy;
  final String? toolKitApprovedBy;

  // Scheduling and assignment fields
  final String? assignedMachine;
  final String? assignedOperator;
  final String originalProgrammer;
  final String? targetStartDate;
  final String? targetEndDate;
  final String? programFileName;

  // Dispatch progress tracking
  final bool challanGenerated;
  final bool logisticsSubmitted;
  final String? lrNumber;
  final String? transportMode;
  final String? expectedDeliveryDate;
  final String? logisticsRemarks;

  // Manual production toggle
  final bool isSentToProduction;

  const OrderModel({
    required this.orderId,
    required this.customerId,
    required this.customerName,
    this.contactPerson,
    this.customerMobile,
    this.customerEmail,
    this.customerGSTIN,
    this.customerAddress,
    required this.productName,
    required this.quantity,
    required this.orderDate,
    required this.deliveryDate,
    required this.status,
    required this.currentStep,
    this.remarks,
    this.poNumber,
    this.poDate,
    this.projectName,
    this.items = const [],
    this.subTotal = 0.0,
    this.gst = 0.0,
    this.totalAmount = 0.0,
    this.modeOfDispatch,
    this.paymentTerms,
    this.deliveryTerms,
    this.attachmentName,
    this.issuedMaterialName,
    this.issuedMaterialQty,
    this.issuedToolKitName,
    this.issuedToolQty,
    this.rawMaterialApprovedBy,
    this.toolKitApprovedBy,
    this.assignedMachine,
    this.assignedOperator,
    this.originalProgrammer = '',
    this.targetStartDate,
    this.targetEndDate,
    this.programFileName,
    this.challanGenerated = false,
    this.logisticsSubmitted = false,
    this.lrNumber,
    this.transportMode,
    this.expectedDeliveryDate,
    this.logisticsRemarks,
    this.isSentToProduction = false,
  });

  factory OrderModel.fromMap(Map<String, dynamic> map) => OrderModel(
        orderId: map['orderId'] ?? '',
        customerId: map['customerId'] ?? '',
        customerName: map['customerName'] ?? '',
        contactPerson: map['contactPerson'],
        customerMobile: map['customerMobile'],
        customerEmail: map['customerEmail'],
        customerGSTIN: map['customerGSTIN'],
        customerAddress: map['customerAddress'],
        productName: map['productName'] ?? '',
        quantity: map['quantity'] ?? 0,
        orderDate: DateTime.tryParse(map['orderDate'] ?? '') ?? DateTime.now(),
        deliveryDate: DateTime.tryParse(map['deliveryDate'] ?? '') ?? DateTime.now(),
        status: map['status'] ?? 'pending',
        currentStep: map['currentStep'] ?? 1,
        remarks: map['remarks'],
        poNumber: map['poNumber'],
        poDate: map['poDate'] != null ? DateTime.tryParse(map['poDate']) : null,
        projectName: map['projectName'],
        items: (map['items'] as List?)?.map((i) => OrderItemModel.fromMap(i)).toList() ?? [],
        subTotal: (map['subTotal'] ?? 0.0).toDouble(),
        gst: (map['gst'] ?? 0.0).toDouble(),
        totalAmount: (map['totalAmount'] ?? 0.0).toDouble(),
        modeOfDispatch: map['modeOfDispatch'],
        paymentTerms: map['paymentTerms'],
        deliveryTerms: map['deliveryTerms'],
        attachmentName: map['attachmentName'],
        assignedMachine: map['assignedMachine'],
        assignedOperator: map['assignedOperator'],
        originalProgrammer: map['originalProgrammer'] ?? '',
        targetStartDate: map['targetStartDate'],
        targetEndDate: map['targetEndDate'],
        programFileName: map['programFileName'],
        issuedMaterialName: map['issuedMaterialName'] ?? map['selectedMaterialName'],
        issuedMaterialQty: (map['issuedMaterialQty'] ?? map['materialIssueQty'] ?? 0.0).toDouble(),
        issuedToolKitName: map['issuedToolKitName'] ?? map['selectedToolKitName'],
        issuedToolQty: (map['issuedToolQty'] ?? map['toolIssueQty'] ?? 0).toInt(),
        rawMaterialApprovedBy: map['rawMaterialApprovedBy']?.toString(),
        toolKitApprovedBy: map['toolKitApprovedBy']?.toString(),
        challanGenerated: map['challanGenerated'] ?? false,
        logisticsSubmitted: map['logisticsSubmitted'] ?? false,
        lrNumber: map['lrNumber'],
        transportMode: map['transportMode'],
        expectedDeliveryDate: map['expectedDeliveryDate'],
        logisticsRemarks: map['logisticsRemarks'],
        isSentToProduction: map['isSentToProduction'] ?? false,
      );

  Map<String, dynamic> toMap() {
    double orderRate = subTotal;
    if (items.isNotEmpty) {
      orderRate = items.first.rate;
    }

    return {
      'orderId': orderId,
      'customerId': customerId,
      'customerName': customerName,
      'contactPerson': contactPerson,
      'customerMobile': customerMobile,
      'customerEmail': customerEmail,
      'customerGSTIN': customerGSTIN,
      'customerAddress': customerAddress,
      'productName': productName,
      'quantity': quantity,
      'rate': orderRate,
      'orderDate': orderDate.toIso8601String(),
      'deliveryDate': deliveryDate.toIso8601String(),
      'status': status,
      'currentStep': currentStep,
      'remarks': remarks,
      'poNumber': poNumber,
      'poDate': poDate?.toIso8601String(),
      'projectName': projectName,
      'items': items.map((i) => i.toMap()).toList(),
      'subTotal': subTotal,
      'gst': gst,
      'totalAmount': totalAmount,
      'modeOfDispatch': modeOfDispatch,
      'paymentTerms': paymentTerms,
      'deliveryTerms': deliveryTerms,
      'attachmentName': attachmentName,
      'assignedMachine': assignedMachine,
      'assignedOperator': assignedOperator,
      'originalProgrammer': originalProgrammer,
      'targetStartDate': targetStartDate,
      'targetEndDate': targetEndDate,
      'programFileName': programFileName,
      'issuedMaterialName': issuedMaterialName,
      'issuedMaterialQty': issuedMaterialQty,
      'issuedToolKitName': issuedToolKitName,
      'issuedToolQty': issuedToolQty,
      'rawMaterialApprovedBy': rawMaterialApprovedBy,
      'toolKitApprovedBy': toolKitApprovedBy,
      'isSentToProduction': isSentToProduction,
    };
  }

  OrderModel copyWith({
    int? currentStep,
    String? status,
    String? remarks,
    String? attachmentName,
    String? assignedMachine,
    String? assignedOperator,
    String? originalProgrammer,
    String? targetStartDate,
    String? targetEndDate,
    String? programFileName,
    List<OrderItemModel>? items,
    String? rawMaterialApprovedBy,
    String? toolKitApprovedBy,
    bool? challanGenerated,
    bool? logisticsSubmitted,
    String? lrNumber,
    String? transportMode,
    String? expectedDeliveryDate,
    String? logisticsRemarks,
    bool? isSentToProduction,
  }) =>
      OrderModel(
        orderId: orderId,
        customerId: customerId,
        customerName: customerName ?? this.customerName,
        contactPerson: contactPerson ?? this.contactPerson,
        customerMobile: customerMobile ?? this.customerMobile,
        customerEmail: customerEmail ?? this.customerEmail,
        customerGSTIN: customerGSTIN ?? this.customerGSTIN,
        customerAddress: customerAddress ?? this.customerAddress,
        productName: productName ?? this.productName,
        quantity: quantity,
        orderDate: orderDate,
        deliveryDate: deliveryDate,
        status: status ?? this.status,
        currentStep: currentStep ?? this.currentStep,
        remarks: remarks ?? this.remarks,
        poNumber: poNumber,
        poDate: poDate,
        projectName: projectName,
        items: items ?? this.items,
        subTotal: subTotal,
        gst: gst,
        totalAmount: totalAmount,
        modeOfDispatch: modeOfDispatch,
        paymentTerms: paymentTerms,
        deliveryTerms: deliveryTerms,
        attachmentName: attachmentName ?? this.attachmentName,
        assignedMachine: assignedMachine ?? this.assignedMachine,
        assignedOperator: assignedOperator ?? this.assignedOperator,
        originalProgrammer: originalProgrammer ?? this.originalProgrammer,
        targetStartDate: targetStartDate ?? this.targetStartDate,
        targetEndDate: targetEndDate ?? this.targetEndDate,
        programFileName: programFileName ?? this.programFileName,
        issuedMaterialName: issuedMaterialName ?? this.issuedMaterialName,
        issuedMaterialQty: issuedMaterialQty ?? this.issuedMaterialQty,
        issuedToolKitName: issuedToolKitName ?? this.issuedToolKitName,
        issuedToolQty: issuedToolQty ?? this.issuedToolQty,
        rawMaterialApprovedBy: rawMaterialApprovedBy ?? this.rawMaterialApprovedBy,
        toolKitApprovedBy: toolKitApprovedBy ?? this.toolKitApprovedBy,
        challanGenerated: challanGenerated ?? this.challanGenerated,
        logisticsSubmitted: logisticsSubmitted ?? this.logisticsSubmitted,
        lrNumber: lrNumber ?? this.lrNumber,
        transportMode: transportMode ?? this.transportMode,
        expectedDeliveryDate: expectedDeliveryDate ?? this.expectedDeliveryDate,
        logisticsRemarks: logisticsRemarks ?? this.logisticsRemarks,
        isSentToProduction: isSentToProduction ?? this.isSentToProduction,
      );
}
