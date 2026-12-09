import 'dart:typed_data';
import 'package:techno_cart/models/attendance_model.dart';
import 'package:techno_cart/services/api_service.dart';

class AttendanceService {
  /// Upload Excel file (.xls / .xlsx) and directly save attendance records
  static Future<Map<String, dynamic>> uploadAttendanceFile(
    Uint8List bytes,
    String filename, {
    String? targetMonth,
  }) async {
    try {
      final fields = <String, String>{};
      if (targetMonth != null && targetMonth.trim().isNotEmpty) {
        fields['targetMonth'] = targetMonth.trim();
      }
      final res = await ApiService.uploadFile('/attendance/upload', filename, bytes, fields: fields);
      if (res is Map<String, dynamic>) {
        return res;
      }
      throw Exception('Failed to upload attendance file.');
    } catch (e) {
      throw _cleanError(e);
    }
  }

  /// Parse Excel file for preview & editing without saving to DB yet
  static Future<Map<String, dynamic>> parseAttendanceFileForPreview(
    Uint8List bytes,
    String filename, {
    String? targetMonth,
  }) async {
    try {
      final fields = <String, String>{'preview': 'true'};
      if (targetMonth != null && targetMonth.trim().isNotEmpty) {
        fields['targetMonth'] = targetMonth.trim();
      }
      dynamic res;
      try {
        res = await ApiService.uploadFile('/attendance/parse', filename, bytes, fields: fields);
      } catch (_) {
        // Fallback to /attendance/upload?preview=true if route alias is not yet reloaded
        res = await ApiService.uploadFile('/attendance/upload?preview=true', filename, bytes, fields: fields);
      }
      if (res is Map<String, dynamic>) {
        return res;
      }
      throw Exception('Failed to parse attendance file.');
    } catch (e) {
      throw _cleanError(e);
    }
  }

  /// Confirm and save verified / edited attendance and payroll records into DB
  static Future<Map<String, dynamic>> confirmAndSaveAttendance({
    required List<dynamic> records,
    required List<dynamic> payrolls,
    String? targetMonth,
  }) async {
    try {
      final body = {
        'records': records,
        'payrolls': payrolls,
        if (targetMonth != null && targetMonth.trim().isNotEmpty) 'targetMonth': targetMonth.trim(),
      };
      final res = await ApiService.post('/attendance/confirm-save', body);
      if (res is Map<String, dynamic>) {
        return res;
      }
      throw Exception('Failed to save attendance records.');
    } catch (e) {
      throw _cleanError(e);
    }
  }

  /// Get date-wise attendance records and KPI summary
  static Future<Map<String, dynamic>> getAttendanceReport({
    String? date,
    String? month,
    String? search,
    String? status,
    String? department,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final params = <String>[];
      if (date != null && date.trim().isNotEmpty) {
        params.add('date=${Uri.encodeComponent(date.trim())}');
      }
      if (month != null && month.trim().isNotEmpty) {
        params.add('month=${Uri.encodeComponent(month.trim())}');
      }
      if (search != null && search.trim().isNotEmpty) {
        params.add('search=${Uri.encodeComponent(search.trim())}');
      }
      if (status != null && status.trim().isNotEmpty && status.toLowerCase() != 'all') {
        params.add('status=${Uri.encodeComponent(status.trim())}');
      }
      if (department != null && department.trim().isNotEmpty && department.toLowerCase() != 'all') {
        params.add('department=${Uri.encodeComponent(department.trim())}');
      }
      params.add('page=$page');
      params.add('limit=$limit');

      final queryStr = params.isNotEmpty ? '?${params.join('&')}' : '';
      final res = await ApiService.get('/attendance$queryStr');

      if (res is Map<String, dynamic>) {
        final List rawList = res['records'] ?? [];
        final records = rawList.map((e) => AttendanceModel.fromMap(e)).toList();
        final List rawPayrolls = res['payrolls'] ?? [];
        final payrolls = rawPayrolls.map((e) => EmployeePayrollModel.fromMap(e)).toList();
        final kpiMap = res['kpis'] is Map<String, dynamic> ? res['kpis'] : <String, dynamic>{};
        final kpis = AttendanceKpiModel.fromMap(kpiMap);
        final pagination = res['pagination'] ?? {};

        return {
          'records': records,
          'payrolls': payrolls,
          'kpis': kpis,
          'pagination': pagination,
        };
      }
      return {
        'records': <AttendanceModel>[],
        'payrolls': <EmployeePayrollModel>[],
        'kpis': AttendanceKpiModel.empty(),
        'pagination': {},
      };
    } catch (e) {
      throw _cleanError(e);
    }
  }

  /// Update single attendance record
  static Future<void> updateAttendance(String id, Map<String, dynamic> data) async {
    try {
      await ApiService.put('/attendance/$id', data);
    } catch (e) {
      throw _cleanError(e);
    }
  }

  /// Delete single attendance record
  static Future<void> deleteAttendance(String id) async {
    try {
      await ApiService.delete('/attendance/$id');
    } catch (e) {
      throw _cleanError(e);
    }
  }

  static String _cleanError(dynamic e) {
    String msg = e.toString();
    return msg.replaceAll(RegExp(r'^(Exception:\s*|API Connection Error:\s*)+'), '').trim();
  }
}
