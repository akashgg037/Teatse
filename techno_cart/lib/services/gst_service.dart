import 'package:techno_cart/services/api_service.dart';

class GstDetails {
  final String gstin;
  final String companyName;
  final String? tradeName;
  final String? legalName;
  final String panNumber;
  final String? address;
  final String? pincode;
  final String? state;
  final String? status;

  GstDetails({
    required this.gstin,
    required this.companyName,
    this.tradeName,
    this.legalName,
    required this.panNumber,
    this.address,
    this.pincode,
    this.state,
    this.status,
  });

  factory GstDetails.fromJson(Map<String, dynamic> json) {
    return GstDetails(
      gstin: json['gstin']?.toString() ?? '',
      companyName: json['companyName']?.toString() ?? json['tradeName']?.toString() ?? json['legalName']?.toString() ?? '',
      tradeName: json['tradeName']?.toString(),
      legalName: json['legalName']?.toString(),
      panNumber: json['panNumber']?.toString() ?? '',
      address: json['address']?.toString(),
      pincode: json['pincode']?.toString(),
      state: json['state']?.toString(),
      status: json['status']?.toString(),
    );
  }
}

class GstService {
  static Future<GstDetails> fetchGstDetails(String gstin) async {
    var cleanGst = gstin.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleanGst.length == 15) {
      final chars = cleanGst.split('');
      if (chars[12] == 'I' || chars[12] == 'L') {
        chars[12] = '1';
      }
      cleanGst = chars.join('');
    }

    if (cleanGst.length != 15) {
      throw Exception('GST Number must be exactly 15 characters.');
    }

    final response = await ApiService.get('/gst/$cleanGst');
    if (response is Map && response['success'] == true && response['data'] != null) {
      return GstDetails.fromJson(Map<String, dynamic>.from(response['data']));
    } else if (response is Map && response['data'] != null) {
      return GstDetails.fromJson(Map<String, dynamic>.from(response['data']));
    } else {
      final msg = (response is Map ? response['message'] : null) ?? 'Failed to retrieve GST details';
      throw Exception(msg);
    }
  }
}
