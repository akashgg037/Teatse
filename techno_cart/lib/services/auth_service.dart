import 'package:shared_preferences/shared_preferences.dart';
import 'package:techno_cart/models/user_model.dart';
import 'package:techno_cart/services/api_service.dart';

class AuthService {
  /// Login using Email OR Employee ID + Password.
  /// Returns [UserModel] on success, throws Exception on failure or restricted role.
  static Future<UserModel?> login(String identifier, String password, {bool isDesktop = false}) async {
    try {
      final res = await ApiService.post('/auth/login', {
        'email': identifier.trim(),
        'password': password.trim(),
        'isDesktop': isDesktop,
      });
      
      final String token = res['token'];
      final String role = res['role'];
      final String username = res['username'];
      final String employeeCode = res['employeeCode'] ?? 'EMP000';
      
      ApiService.token = token;
      ApiService.userRole = role;
      ApiService.username = username;

      // Save session credentials locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', token);
      await prefs.setString('role', role);
      await prefs.setString('username', username);
      await prefs.setString('email', identifier.trim());
      
      return UserModel(
        id: '1',
        name: username,
        email: identifier.trim(),
        employeeId: employeeCode,
        employeeCode: employeeCode,
        role: role,
      );
    } catch (e) {
      final errStr = e.toString();
      if (errStr.contains('restricted') || errStr.contains('Mobile & Tablet')) {
        rethrow;
      }
      return null;
    }
  }

  /// Login for Operator using PIN Code (Mobile & Tablet views only)
  static Future<UserModel?> pinLogin(String pin) async {
    try {
      final res = await ApiService.post('/auth/pin-login', {
        'pin': pin.trim(),
      });
      
      final String token = res['token'];
      final String role = res['role'];
      final String username = res['username'];
      final String employeeCode = res['employeeCode'] ?? '';
      
      ApiService.token = token;
      ApiService.userRole = role;
      ApiService.username = username;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', token);
      await prefs.setString('role', role);
      await prefs.setString('username', username);
      
      return UserModel(
        id: '1',
        name: username,
        email: '',
        employeeId: employeeCode,
        employeeCode: employeeCode,
        role: role,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Request Mobile OTP for Admin, Manager, Programmer, Quality roles
  static Future<Map<String, dynamic>> sendOtp(String mobile) async {
    try {
      final res = await ApiService.post('/auth/send-otp', {
        'mobile': mobile.trim(),
      });
      return {
        'success': true,
        'message': res['message'] ?? 'OTP sent successfully!',
        'mobile': res['mobile'] ?? mobile.trim(),
      };
    } catch (e) {
      return {
        'success': false,
        'message': e.toString().replaceFirst('Exception: ', ''),
      };
    }
  }

  /// Verify Mobile OTP and complete login
  static Future<UserModel?> verifyOtp(String mobile, String otp, {bool isDesktop = false}) async {
    try {
      final res = await ApiService.post('/auth/verify-otp', {
        'mobile': mobile.trim(),
        'otp': otp.trim(),
        'isDesktop': isDesktop,
      });

      final String token = res['token'];
      final String role = res['role'];
      final String username = res['username'];
      final String employeeCode = res['employeeCode'] ?? 'EMP000';

      ApiService.token = token;
      ApiService.userRole = role;
      ApiService.username = username;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', token);
      await prefs.setString('role', role);
      await prefs.setString('username', username);

      return UserModel(
        id: '1',
        name: username,
        email: '',
        employeeId: employeeCode,
        employeeCode: employeeCode,
        role: role,
      );
    } catch (e) {
      rethrow;
    }
  }

  static Future<void> Function()? onLogoutCallback;

  static Future<void> logout() async {
    if (onLogoutCallback != null) {
      try {
        await onLogoutCallback!();
      } catch (_) {}
    }
    ApiService.token = null;
    ApiService.userRole = null;
    ApiService.username = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('role');
    await prefs.remove('username');
    await prefs.remove('email');
  }

  static Future<bool> verifyToken() async {
    if (ApiService.token == null || ApiService.token!.isEmpty) return false;
    try {
      final res = await ApiService.get('/auth/verify');
      if (res != null && res['valid'] == true) {
        if (res['user'] != null) {
          final u = Map<String, dynamic>.from(res['user']);
          if (u['role'] != null) {
            final String serverRole = u['role'].toString().toLowerCase();
            ApiService.userRole = serverRole;
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('role', serverRole);
          }
          if (u['username'] != null) {
            final String serverUsername = u['username'].toString();
            ApiService.username = serverUsername;
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('username', serverUsername);
          }
        }
        return true;
      }
      return false;
    } catch (e) {
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('401') || errStr.contains('unauthorized') || errStr.contains('revoked')) {
        await logout();
        return false;
      }
      // If server is temporarily restarting or unreachable, preserve local active session
      return true;
    }
  }

  static Future<Map<String, dynamic>?> getCurrentUser() async {
    try {
      final res = await ApiService.get('/auth/verify');
      if (res != null && res['valid'] == true && res['user'] != null) {
        return Map<String, dynamic>.from(res['user']);
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final res = await ApiService.post('/auth/change-password', {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
      return {
        'success': true,
        'message': res['message'] ?? 'Password updated successfully!',
      };
    } catch (e) {
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String username,
    required String email,
    String? phone,
  }) async {
    try {
      final res = await ApiService.put('/auth/profile', {
        'username': username,
        'email': email,
        if (phone != null) 'phone': phone,
      });

      final prefs = await SharedPreferences.getInstance();
      if (res['user'] != null) {
        if (res['user']['username'] != null) {
          ApiService.username = res['user']['username'];
          await prefs.setString('username', res['user']['username']);
        }
        if (res['user']['email'] != null) {
          await prefs.setString('email', res['user']['email']);
        }
      }
      return {
        'success': true,
        'message': res['message'] ?? 'Profile updated successfully!',
      };
    } catch (e) {
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }
}

