import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const String _defaultMobileUrl =
      'http://192.168.1.31:8000';

  static const String _webUrl =
      'http://127.0.0.1:8000';

  static const String _serverKey = 'server_base_url';
  static const String _tokenKey = 'access_token';

  static String _mobileUrl = _defaultMobileUrl;

  static String get baseUrl =>
      kIsWeb ? _webUrl : _mobileUrl;

  static String? token;
  static String? currentUserEmail;
  static String? currentUserName;
  static String? currentUserRole;

  static void Function()? onSessionChanged;

  static bool get isAdmin =>
      (currentUserRole ?? '').toLowerCase() == 'admin';

  // ==========================================
  // DYNAMIC SERVER CONNECTION SETTINGS
  // ==========================================

  static String get serverIp =>
      Uri.parse(baseUrl).host;

  static int get serverPort =>
      Uri.parse(baseUrl).port;

  static String _buildServerUrl(
    String ip,
    int port,
  ) {
    final cleanIp = ip.trim();
    final parts = cleanIp.split('.');

    if (parts.length != 4 ||
        parts.any((part) =>
            !RegExp(r'^\d{1,3}$').hasMatch(part) ||
            (int.tryParse(part) ?? 256) > 255)) {
      throw Exception('Invalid IPv4 address.');
    }

    final numbers = parts.map(int.parse).toList();

    final isPrivate =
        numbers[0] == 10 ||
        (numbers[0] == 192 && numbers[1] == 168) ||
        (numbers[0] == 172 &&
            numbers[1] >= 16 &&
            numbers[1] <= 31);

    if (!isPrivate) {
      throw Exception(
        'Enter your laptop private network IP address.',
      );
    }

    if (port < 1 || port > 65535) {
      throw Exception('Invalid server port.');
    }

    return Uri(
      scheme: 'http',
      host: cleanIp,
      port: port,
    ).toString();
  }

  // Load the saved mobile server address.

  static Future<void> loadServerSettings() async {
    if (kIsWeb) return;

    final prefs = await SharedPreferences.getInstance();

    final savedUrl = prefs.getString(_serverKey);

    if (savedUrl != null && savedUrl.isNotEmpty) {
      try {
        final uri = Uri.parse(savedUrl);

        _mobileUrl = _buildServerUrl(
          uri.host,
          uri.port,
        );
      } catch (_) {
        _mobileUrl = _defaultMobileUrl;
      }
    }
  }

  // Test the connection without sending login credentials.

  static Future<bool> testServerConnection({
    required String ip,
    int port = 8000,
  }) async {
    try {
      final url = _buildServerUrl(ip, port);

      final response = await http
          .get(Uri.parse('$url/'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) {
        return false;
      }

      final data = jsonDecode(response.body);

      return data is Map && data['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  // Save the new address only if the server responds.

  static Future<void> saveServerSettings({
    required String ip,
    int port = 8000,
  }) async {
    if (kIsWeb) {
      throw Exception(
        'Server settings are intended for the mobile app.',
      );
    }

    final newUrl = _buildServerUrl(ip, port);

    final connected = await testServerConnection(
      ip: ip,
      port: port,
    );

    if (!connected) {
      throw Exception(
        'Cannot connect to server. '
        'Check the IP address, Wi-Fi, and backend.',
      );
    }

    final prefs = await SharedPreferences.getInstance();

    final changed = newUrl != _mobileUrl;

    await prefs.setString(_serverKey, newUrl);

    _mobileUrl = newUrl;

    // Clear the previous session when changing servers.

    if (changed) {
      await logout();
    }
  }

  // ==========================================
  // JWT TOKEN EXPIRATION
  // ==========================================

  static DateTime? get tokenExpiry {
    final t = token;

    if (t == null || t.isEmpty) return null;

    try {
      final parts = t.split('.');

      if (parts.length != 3) return null;

      final normalized = base64Url.normalize(parts[1]);

      final payload = jsonDecode(
        utf8.decode(base64Url.decode(normalized)),
      ) as Map<String, dynamic>;

      final exp = payload['exp'];

      if (exp is num) {
        return DateTime.fromMillisecondsSinceEpoch(
          (exp * 1000).round(),
          isUtc: true,
        );
      }
    } catch (_) {}

    return null;
  }

  // ==========================================
  // LOAD SAVED SESSION
  // ==========================================

  static Future<bool> loadSavedToken() async {
    await loadServerSettings();

    final prefs = await SharedPreferences.getInstance();

    token = prefs.getString(_tokenKey);

    currentUserEmail = prefs.getString('user_email');

    currentUserName =
        prefs.getString('full_name') ??
        prefs.getString('user_name');

    currentUserRole =
        prefs.getString('user_role') ?? 'user';

    return token != null && token!.isNotEmpty;
  }

  // ==========================================
  // REFRESH USER PROFILE
  // ==========================================

  static Future<bool> refreshProfile() async {
    if (token == null || token!.isEmpty) return false;

    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/auth/me'),
            headers: {
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 401) {
        await logout();
        return false;
      }

      if (res.statusCode == 200) {
        final data =
            jsonDecode(res.body) as Map<String, dynamic>;

        await _saveProfile(
          data['full_name'] as String?,
          data['email'] as String?,
          data['role'] as String?,
        );
      }

      return true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> _saveProfile(
    String? name,
    String? email,
    String? role,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    final safeName =
        (name != null && name.trim().isNotEmpty)
            ? name.trim()
            : (email ?? '').split('@').first;

    currentUserName = safeName;

    await prefs.setString('full_name', safeName);
    await prefs.setString('user_name', safeName);

    if (email != null && email.isNotEmpty) {
      currentUserEmail = email;

      await prefs.setString('user_email', email);
    }

    if (role != null && role.isNotEmpty) {
      currentUserRole = role;

      await prefs.setString('user_role', role);
    }
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_tokenKey);
    await prefs.remove('user_email');
    await prefs.remove('user_name');
    await prefs.remove('full_name');
    await prefs.remove('user_role');

    // Keep saved server settings after logout.

    token = null;
    currentUserEmail = null;
    currentUserName = null;
    currentUserRole = null;

    onSessionChanged?.call();
  }

  // ==========================================
  // CAPTCHA & SECURITY QUESTIONS
  // ==========================================

  Future<Map<String, String>> fetchCaptcha() async {
    final res = await http.get(
      Uri.parse('$baseUrl/auth/captcha'),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }

    final data =
        jsonDecode(res.body) as Map<String, dynamic>;

    return {
      'captcha_id': data['captcha_id'] as String,
      'challenge': data['challenge'] as String,
    };
  }

  Future<List<String>> fetchSecurityQuestionsBank() async {
    final res = await http.get(
      Uri.parse('$baseUrl/auth/security-questions'),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }

    final data =
        jsonDecode(res.body) as Map<String, dynamic>;

    return (data['questions'] as List).cast<String>();
  }

  Future<List<String>> fetchUserSecurityQuestions({
    required String email,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/user-security-questions'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }

    final data =
        jsonDecode(res.body) as Map<String, dynamic>;

    return (data['questions'] as List).cast<String>();
  }

  Future<void> resetPasswordWithQuestions({
    required String email,
    required List<Map<String, String>> answers,
    required String newPassword,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final res = await http.post(
      Uri.parse(
        '$baseUrl/auth/reset-password-with-questions',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'answers': answers,
        'new_password': newPassword,
        'captcha_id': captchaId,
        'captcha_answer': captchaAnswer,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // OTP METHODS (REGISTRATION)
  // ==========================================

  Future<void> sendOtp(String email) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/send-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  Future<void> verifyOtpAndRegister({
    required String email,
    required String otp,
    required String fullName,
    required String password,
    required List<Map<String, String>> securityQuestions,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/verify-otp-and-register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'otp': otp,
        'full_name': fullName,
        'password': password,
        'security_questions': securityQuestions,
        'captcha_id': captchaId,
        'captcha_answer': captchaAnswer,
      }),
    );

    if (res.statusCode != 201) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // FORGOT PASSWORD METHODS
  // ==========================================

  Future<void> sendResetOtp(String email) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/send-reset-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  Future<void> verifyResetOtp({
    required String email,
    required String otp,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/verify-reset-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'otp': otp,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/reset-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'otp': otp,
        'new_password': newPassword,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // REGISTRATION
  // ==========================================

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': fullName,
        'email': email,
        'password': password,
      }),
    );

    if (res.statusCode != 201) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // LOGIN
  // ==========================================

  Future<void> login({
    required String email,
    required String password,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'captcha_id': captchaId,
        'captcha_answer': captchaAnswer,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }

    final data =
        jsonDecode(res.body) as Map<String, dynamic>;

    token = data['access_token'] as String;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_tokenKey, token!);

    await _saveProfile(
      data['full_name'] as String?,
      data['email'] as String? ?? email,
      null,
    );

    await refreshProfile();

    onSessionChanged?.call();
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  String _errorMessage(http.Response res) {
    try {
      final detail = jsonDecode(res.body)['detail'];

      if (detail is String) return detail;
    } catch (_) {}

    return 'Request failed (${res.statusCode})';
  }
}