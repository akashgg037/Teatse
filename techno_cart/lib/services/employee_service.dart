import 'package:techno_cart/models/employee_model.dart';
import 'package:techno_cart/services/api_service.dart';

class EmployeeService {
  static Future<List<EmployeeModel>> getEmployees() async {
    try {
      final List res = await ApiService.get('/employees');
      return res.map((e) => EmployeeModel.fromMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<EmployeeModel?> getEmployeeById(String id) async {
    try {
      final List res = await ApiService.get('/employees');
      final match = res.firstWhere((e) => e['employeeId'] == id, orElse: () => null);
      if (match != null) {
        return EmployeeModel.fromMap(match);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> addEmployee(EmployeeModel employee, String password) async {
    try {
      await ApiService.post('/employees', {
        'name': employee.name,
        'email': employee.email,
        'role': employee.role,
        'phone': employee.mobile,
        'password': password,
        'employeeCode': employee.employeeCode,
        'pin': employee.pin,
      });
    } catch (e) {
      throw _cleanError(e);
    }
  }

  static Future<void> updateEmployee(EmployeeModel employee, {String? password}) async {
    try {
      await ApiService.put('/employees/${employee.employeeId}', {
        'name': employee.name,
        'email': employee.email,
        'role': employee.role,
        'phone': employee.mobile,
        'password': password,
        'isActive': employee.isActive,
        'employeeCode': employee.employeeCode,
        'pin': employee.pin,
      });
    } catch (e) {
      throw _cleanError(e);
    }
  }

  static Future<void> deleteEmployee(String id) async {
    try {
      await ApiService.delete('/employees/$id');
    } catch (e) {
      throw _cleanError(e);
    }
  }

  static String _cleanError(dynamic e) {
    String msg = e.toString();
    return msg.replaceAll(RegExp(r'^(Exception:\s*|API Connection Error:\s*)+'), '').trim();
  }

  static String generateId() =>
      'EMP${DateTime.now().millisecondsSinceEpoch.toString().substring(10)}';
}
