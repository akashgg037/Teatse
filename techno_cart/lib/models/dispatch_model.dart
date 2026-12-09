class DispatchModel {
  final String dispatchId;
  final String orderId;
  final String vehicleNo;
  final String driverName;
  final String driverContact;
  final DateTime dispatchDate;
  final String destination;
  final String challanNo;
  final String invoiceNo;
  final String? trackingId;
  final String? lrNumber;
  final String status; // pending | dispatched | delivered

  const DispatchModel({
    required this.dispatchId,
    required this.orderId,
    required this.vehicleNo,
    required this.driverName,
    required this.driverContact,
    required this.dispatchDate,
    required this.destination,
    required this.challanNo,
    required this.invoiceNo,
    this.trackingId,
    this.lrNumber,
    required this.status,
  });

  factory DispatchModel.fromMap(Map<String, dynamic> m) => DispatchModel(
        dispatchId: m['dispatchId'] ?? '',
        orderId: m['orderId'] ?? '',
        vehicleNo: m['vehicleNo'] ?? '',
        driverName: m['driverName'] ?? '',
        driverContact: m['driverContact'] ?? '',
        dispatchDate:
            DateTime.tryParse(m['dispatchDate'] ?? '') ?? DateTime.now(),
        destination: m['destination'] ?? '',
        challanNo: m['challanNo'] ?? '',
        invoiceNo: m['invoiceNo'] ?? '',
        trackingId: m['trackingId'],
        lrNumber: m['lrNumber'],
        status: m['status'] ?? 'pending',
      );

  Map<String, dynamic> toMap() => {
        'dispatchId': dispatchId,
        'orderId': orderId,
        'vehicleNo': vehicleNo,
        'driverName': driverName,
        'driverContact': driverContact,
        'dispatchDate': dispatchDate.toIso8601String(),
        'destination': destination,
        'challanNo': challanNo,
        'invoiceNo': invoiceNo,
        'trackingId': trackingId,
        'lrNumber': lrNumber,
        'status': status,
      };
}
