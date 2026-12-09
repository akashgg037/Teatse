import 'package:flutter/foundation.dart';

class ProductionHistoryModel {
  final String id;
  final String orderId;
  final String itemName;
  final String customerName;
  final int setupNumber;
  final String setupName;
  final String operatorName;
  final String assignedBy;
  final String originalProgrammer;
  final String machineName;
  final int goodQty;
  final int scrapQty;
  final int durationSeconds;
  final DateTime? startTime;
  final DateTime? endTime;
  final String actionType;
  final String remarks;
  final DateTime timestamp;

  ProductionHistoryModel({
    required this.id,
    required this.orderId,
    required this.itemName,
    this.customerName = '',
    this.setupNumber = 1,
    this.setupName = '',
    required this.operatorName,
    this.assignedBy = '',
    this.originalProgrammer = '',
    this.machineName = '',
    this.goodQty = 0,
    this.scrapQty = 0,
    this.durationSeconds = 0,
    this.startTime,
    this.endTime,
    this.actionType = 'SETUP_EXECUTION',
    this.remarks = '',
    required this.timestamp,
  });

  factory ProductionHistoryModel.fromJson(Map<String, dynamic> json) {
    return ProductionHistoryModel(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      itemName: json['itemName']?.toString() ?? '',
      customerName: json['customerName']?.toString() ?? '',
      setupNumber: (json['setupNumber'] is num)
          ? (json['setupNumber'] as num).toInt()
          : int.tryParse(json['setupNumber']?.toString() ?? '1') ?? 1,
      setupName: json['setupName']?.toString() ?? '',
      operatorName: json['operatorName']?.toString() ?? '',
      assignedBy: json['assignedBy']?.toString() ?? '',
      originalProgrammer: json['originalProgrammer']?.toString() ?? '',
      machineName: json['machineName']?.toString() ?? '',
      goodQty: (json['goodQty'] is num)
          ? (json['goodQty'] as num).toInt()
          : int.tryParse(json['goodQty']?.toString() ?? '0') ?? 0,
      scrapQty: (json['scrapQty'] is num)
          ? (json['scrapQty'] as num).toInt()
          : int.tryParse(json['scrapQty']?.toString() ?? '0') ?? 0,
      durationSeconds: (json['durationSeconds'] is num)
          ? (json['durationSeconds'] as num).toInt()
          : int.tryParse(json['durationSeconds']?.toString() ?? '0') ?? 0,
      startTime: json['startTime'] != null ? DateTime.tryParse(json['startTime'].toString()) : null,
      endTime: json['endTime'] != null ? DateTime.tryParse(json['endTime'].toString()) : null,
      actionType: json['actionType']?.toString() ?? 'SETUP_EXECUTION',
      remarks: json['remarks']?.toString() ?? '',
      timestamp: json['timestamp'] != null
          ? (DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'orderId': orderId,
      'itemName': itemName,
      'customerName': customerName,
      'setupNumber': setupNumber,
      'setupName': setupName,
      'operatorName': operatorName,
      'assignedBy': assignedBy,
      'originalProgrammer': originalProgrammer,
      'machineName': machineName,
      'goodQty': goodQty,
      'scrapQty': scrapQty,
      'durationSeconds': durationSeconds,
      'startTime': startTime?.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'actionType': actionType,
      'remarks': remarks,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}
