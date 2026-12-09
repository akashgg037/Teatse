import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AppRouteObserver extends NavigatorObserver {
  String? currentRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name != null) currentRoute = route.settings.name;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute?.settings.name != null) currentRoute = newRoute!.settings.name;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute?.settings.name != null) currentRoute = previousRoute!.settings.name;
  }
}

class ApiService {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static final AppRouteObserver routeObserver = AppRouteObserver();

   static const String _prodBaseUrl = 'http://localhost:5001/api';
   

  // Production Vercel Backend URL:
  //static const String _prodBaseUrl = 'https://techno-hand-backend.vercel.app/api';

  // Environment override (if passed via --dart-define=API_URL=...):
  static const String _envBaseUrl = String.fromEnvironment('API_URL');

  // Dynamic baseUrl (Uses Vercel production URL or --dart-define override):
  static String get baseUrl => _envBaseUrl.isNotEmpty ? _envBaseUrl : _prodBaseUrl;

  static String get serverBaseUrl {
    if (baseUrl.endsWith('/api')) {
      return baseUrl.substring(0, baseUrl.length - 4);
    }
    return baseUrl;
  }

  /// Format any relative file path with the active serverBaseUrl
  static String formatFileUrl(String? url) {
    if (url == null || url.trim().isEmpty) return '';
    final cleanUrl = url.trim();

    if (cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://')) {
      return cleanUrl;
    }

    if (!cleanUrl.startsWith('/')) {
      return '$serverBaseUrl/$cleanUrl';
    }
    return '$serverBaseUrl$cleanUrl';
  }

  static String? token;
  static String? userRole;
  static String? username;


  static Map<String, String> _headers() {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // GET request
  static Future<dynamic> get(String endpoint) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl$endpoint'), headers: _headers());
      return _processResponse(response, endpoint: endpoint);
    } catch (e) {
      throw _cleanError(e);
    }
  }

  // POST request
  static Future<dynamic> post(String endpoint, Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$endpoint'),
        headers: _headers(),
        body: jsonEncode(body),
      );
      return _processResponse(response, endpoint: endpoint);
    } catch (e) {
      throw _cleanError(e);
    }
  }

  // Multipart File POST request
  static Future<dynamic> uploadFile(
    String endpoint,
    String filename,
    List<int> bytes, {
    Map<String, String>? fields,
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$endpoint'));
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      if (fields != null && fields.isNotEmpty) {
        request.fields.addAll(fields);
      }
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
        ),
      );
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return _processResponse(response, endpoint: endpoint);
    } catch (e) {
      throw _cleanError(e);
    }
  }

  // PUT request
  static Future<dynamic> put(String endpoint, Map<String, dynamic> body) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl$endpoint'),
        headers: _headers(),
        body: jsonEncode(body),
      );
      return _processResponse(response, endpoint: endpoint);
    } catch (e) {
      throw _cleanError(e);
    }
  }

  // PATCH request
  static Future<dynamic> patch(String endpoint, Map<String, dynamic> body) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl$endpoint'),
        headers: _headers(),
        body: jsonEncode(body),
      );
      return _processResponse(response, endpoint: endpoint);
    } catch (e) {
      throw _cleanError(e);
    }
  }

  // DELETE request
  static Future<dynamic> delete(String endpoint) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl$endpoint'),
        headers: _headers(),
      );
      return _processResponse(response, endpoint: endpoint);
    } catch (e) {
      throw _cleanError(e);
    }
  }

  static bool _isShowingSessionExpiredDialog = false;

  static void showSessionExpiredDialog() {
    if (_isShowingSessionExpiredDialog) return;
    final navContext = navigatorKey.currentContext;
    if (navContext == null) return;

    // Do NOT show session expired popup if user is already on the Login screen
    if (routeObserver.currentRoute == '/' || routeObserver.currentRoute == '/login') {
      return;
    }

    _isShowingSessionExpiredDialog = true;
    showDialog(
      context: navContext,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
            SizedBox(width: 10),
            Text(
              'Session Expired',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        content: const Text(
          'Your session has expired or your access token is no longer valid. Please log in again to continue.',
          style: TextStyle(fontSize: 14, color: Colors.black87),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF135D38),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () {
              _isShowingSessionExpiredDialog = false;
              Navigator.of(ctx).pop();
              if (navigatorKey.currentState != null) {
                navigatorKey.currentState!.pushNamedAndRemoveUntil('/', (_) => false);
              }
            },
            child: const Text(
              'Log In Again',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ).then((_) {
      _isShowingSessionExpiredDialog = false;
    });
  }

  // Helper to handle responses
  static dynamic _processResponse(http.Response response, {String? endpoint}) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return {};
      return jsonDecode(response.body);
    } else if (response.statusCode == 401) {
      final isAuthEndpoint = endpoint != null && (endpoint.contains('/auth/login') || endpoint.contains('/auth/register'));

      if (!isAuthEndpoint) {
        token = null;
        userRole = null;
        username = null;
        SharedPreferences.getInstance().then((p) => p.clear());
        showSessionExpiredDialog();
        throw 'Session expired. Please log in again.';
      } else {
        // Regular login error (invalid password/user)
        String msg = 'Invalid credentials';
        try {
          final error = jsonDecode(response.body);
          if (error is Map) {
            msg = error['message']?.toString() ?? error['error']?.toString() ?? msg;
          }
        } catch (_) {}
        throw msg;
      }
    } else {
      String msg = 'API request failed (${response.statusCode})';
      try {
        final error = jsonDecode(response.body);
        if (error is Map) {
          msg = error['message']?.toString() ?? error['error']?.toString() ?? msg;
        }
      } catch (_) {}
      throw msg;
    }
  }



  static String _cleanError(dynamic e) {
    String msg = e.toString();
    msg = msg.replaceAll(RegExp(r'^(API Connection Error:\s*|Exception:\s*|ClientException:\s*)+'), '');
    return msg.trim();
  }
}

