import 'package:techno_cart/services/api_service.dart';

class QualityService {
  static String getFinancialYearString([DateTime? date]) {
    final d = date ?? DateTime.now();
    final year = d.year;
    final startYr = d.month >= 4 ? year : year - 1;
    final endYr = startYr + 1;
    final s1 = (startYr % 100).toString().padLeft(2, '0');
    final s2 = (endYr % 100).toString().padLeft(2, '0');
    return '$s1-$s2';
  }

  static String generateQcNo(String orderId) {
    return 'QC/${getFinancialYearString()}/$orderId/01';
  }

  /// Save a quality inspection record to the database.
  static Future<void> saveInspection({
    required String orderId,
    required String productName,
    required List<Map<String, dynamic>> checks,
    required bool passed,
    String? qcNo,
  }) async {
    final parameters = checks
        .map((c) => {
              'parameterName': c['name'] as String,
              'checked': c['pass'] as bool,
              'value': (c['pass'] as bool) ? 'OK' : 'FAIL',
            })
        .toList();

    final finalQcNo = qcNo ?? generateQcNo(orderId);

    await ApiService.post('/quality', {
      'orderId': orderId,
      'qcNo': finalQcNo,
      'productName': productName,
      'inspector': 'QC Inspector',
      'status': passed ? 'Passed' : 'Failed',
      'parameters': parameters,
      'rejections': 0,
      'remarks': passed
          ? 'All checks passed. Product approved for dispatch.'
          : 'Quality check failed. Product returned to production backlog.',
    });
  }

  /// Fetch all past quality inspection records.
  static Future<List<Map<String, dynamic>>> getInspections() async {
    try {
      final List res = await ApiService.get('/quality');
      return res.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
}
