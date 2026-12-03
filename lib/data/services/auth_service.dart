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

  static bool _profileVerified = false;

  static void Function()? onSessionChanged;

  // ==========================================
  // ROLE-BASED ACCESS CONTROL (RBAC)
  // ==========================================

  static const String roleCustomer = 'user';
  static const String roleVendorOwner = 'vendor_owner';
  static const String roleVenueOwner = 'venue_owner';
  static const String roleAdmin = 'admin';

  static const Set<String> publicRoles = {
    roleCustomer,
    roleVendorOwner,
    roleVenueOwner,
  };

  static const Set<String> allowedRoles = {
    roleCustomer,
    roleVendorOwner,
    roleVenueOwner,
    roleAdmin,
  };

  static bool get isLoggedIn {
    final expiry = tokenExpiry;

    return token != null &&
        token!.isNotEmpty &&
        expiry != null &&
        expiry.isAfter(DateTime.now());
  }

  static bool get isProfileVerified =>
      isLoggedIn && _profileVerified;

  static bool get isCustomer =>
      isProfileVerified &&
      currentUserRole == roleCustomer;

  static bool get isVendorOwner =>
      isProfileVerified &&
      currentUserRole == roleVendorOwner;

  static bool get isVenueOwner =>
      isProfileVerified &&
      currentUserRole == roleVenueOwner;

  static bool get isAdmin =>
      isProfileVerified &&
      currentUserRole == roleAdmin;

  static bool get isBusinessOwner =>
      isVendorOwner || isVenueOwner;

  // ==========================================
  // ROLE-BASED PERMISSIONS
  // ==========================================

  static bool get canAddVendor => isVendorOwner;

  static bool get canAddVenue => isVenueOwner;

  static bool get canWriteReviews => isCustomer;

  static bool get canManageListings => isBusinessOwner;

  static bool get canAccessAdminPanel => isAdmin;

  // ==========================================
  // DISPLAY ACCOUNT TYPE
  // ==========================================

  static String get roleDisplayName {
    if (!isLoggedIn) return 'Guest';

    if (!isProfileVerified) {
      return 'Account type unavailable';
    }

    switch (currentUserRole) {
      case roleCustomer:
        return 'Customer';

      case roleVendorOwner:
        return 'Vendor Owner';

      case roleVenueOwner:
        return 'Venue Owner';

      case roleAdmin:
        return 'Administrator';

      default:
        return 'Unknown Account Type';
    }
  }

  static String get roleDescription {
    switch (currentUserRole) {
      case roleCustomer:
        return 'Browse venues and vendors and share reviews.';

      case roleVendorOwner:
        return 'Submit and monitor your vendor business listings.';

      case roleVenueOwner:
        return 'Submit and monitor your event venue listings.';

      case roleAdmin:
        return 'Manage establishments and review submissions.';

      default:
        return 'Explore venues and vendors in Caraga.';
    }
  }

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
        parts.any(
          (part) =>
              !RegExp(r'^\d{1,3}$').hasMatch(part) ||
              (int.tryParse(part) ?? 256) > 255,
        )) {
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

  // Load saved mobile server address.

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

  // Test server connection without sending credentials.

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

  // Save server address only if connection succeeds.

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

    // Clear previous session when changing servers.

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

    // Do not grant permissions using an old cached role.
    // The backend profile must be verified again.

    currentUserRole = null;
    _profileVerified = false;

    if (token == null || token!.isEmpty) {
      currentUserEmail = null;
      currentUserName = null;
      return false;
    }

    // Prevent expired or malformed tokens from restoring
    // an authenticated session.

    if (!isLoggedIn) {
      await logout();
      return false;
    }

    return true;
  }

  // ==========================================
  // REFRESH USER PROFILE
  //
  // Get the current account role directly
  // from the backend.
  // ==========================================

  static Future<bool> refreshProfile() async {
    if (!isLoggedIn) {
      if (token != null) {
        await logout();
      }

      return false;
    }

    final sessionToken = token;
    final sessionUrl = baseUrl;

    _profileVerified = false;
    currentUserRole = null;

    try {
      final res = await http
          .get(
            Uri.parse('$sessionUrl/auth/me'),
            headers: {
              'Authorization': 'Bearer $sessionToken',
            },
          )
          .timeout(const Duration(seconds: 10));

      // Ignore old responses after logout or
      // changing the server address.

      if (token != sessionToken ||
          baseUrl != sessionUrl) {
        return false;
      }

      if (res.statusCode == 401 ||
          res.statusCode == 403) {
        await logout();
        return false;
      }

      if (res.statusCode == 200) {
        final data =
            jsonDecode(res.body) as Map<String, dynamic>;

        final role =
            (data['role'] as String?)
                ?.trim()
                .toLowerCase();

        if (role == null ||
            !allowedRoles.contains(role)) {
          await logout();
          return false;
        }

        await _saveProfile(
          data['full_name'] as String?,
          data['email'] as String?,
          role,
        );

        if (token != sessionToken ||
            baseUrl != sessionUrl) {
          return false;
        }

        _profileVerified = true;

        return isLoggedIn;
      }

      // Keep the local session for temporary server errors,
      // but do not grant role-based permissions.

      return isLoggedIn;
    } catch (_) {
      // Preserve offline browsing when possible.
      // Protected actions remain unavailable until
      // the profile is successfully verified.

      if (token != sessionToken ||
          baseUrl != sessionUrl) {
        return false;
      }

      _profileVerified = false;
      currentUserRole = null;

      return isLoggedIn;
    }
  }

  // ==========================================
  // SAVE USER PROFILE
  // ==========================================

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

    if (role != null && allowedRoles.contains(role)) {
      currentUserRole = role;

      await prefs.setString('user_role', role);
    } else {
      currentUserRole = null;
      _profileVerified = false;

      await prefs.remove('user_role');
    }
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  static Future<void> logout() async {
    // Clear in-memory permissions immediately.

    token = null;
    currentUserEmail = null;
    currentUserName = null;
    currentUserRole = null;
    _profileVerified = false;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_tokenKey);
    await prefs.remove('user_email');
    await prefs.remove('user_name');
    await prefs.remove('full_name');
    await prefs.remove('user_role');

    // Saved server settings are retained.

    onSessionChanged?.call();
  }

  // ==========================================
  // CAPTCHA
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

  // ==========================================
  // SECURITY QUESTIONS
  // ==========================================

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
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }

    final data =
        jsonDecode(res.body) as Map<String, dynamic>;

    return (data['questions'] as List).cast<String>();
  }

  // ==========================================
  // RESET PASSWORD USING SECURITY QUESTIONS
  // ==========================================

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
      headers: {
        'Content-Type': 'application/json',
      },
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
  // SEND REGISTRATION OTP
  // ==========================================

  Future<void> sendOtp(String email) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/send-otp'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // VERIFY OTP AND REGISTER
  //
  // NEW RBAC IMPLEMENTATION:
  // Send selected account type to the backend.
  // ==========================================

  Future<void> verifyOtpAndRegister({
    required String email,
    required String otp,
    required String fullName,
    required String password,
    required List<Map<String, String>> securityQuestions,
    required String captchaId,
    required String captchaAnswer,

    // Default customer role maintains compatibility
    // with the current registration screen.

    String role = roleCustomer,
  }) async {
    final cleanRole = role.trim().toLowerCase();

    // Public registration must not create admin accounts.

    if (!publicRoles.contains(cleanRole)) {
      throw Exception(
        'Please select a valid account type.',
      );
    }

    final res = await http.post(
      Uri.parse('$baseUrl/auth/verify-otp-and-register'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'otp': otp,
        'full_name': fullName,
        'password': password,
        'security_questions': securityQuestions,
        'captcha_id': captchaId,
        'captcha_answer': captchaAnswer,

        // NEW ROLE FIELD

        'role': cleanRole,
      }),
    );

    if (res.statusCode != 201) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // FORGOT PASSWORD - SEND RESET OTP
  // ==========================================

  Future<void> sendResetOtp(String email) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/send-reset-otp'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // VERIFY RESET OTP
  // ==========================================

  Future<void> verifyResetOtp({
    required String email,
    required String otp,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/verify-reset-otp'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'otp': otp,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception(_errorMessage(res));
    }
  }

  // ==========================================
  // RESET PASSWORD USING OTP
  // ==========================================

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/reset-password'),
      headers: {
        'Content-Type': 'application/json',
      },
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
  // LEGACY REGISTRATION METHOD
  //
  // Retained for source compatibility.
  // Registration still requires OTP, CAPTCHA,
  // and security questions.
  // ==========================================

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    String role = roleCustomer,
    String? otp,
    List<Map<String, String>>? securityQuestions,
    String? captchaId,
    String? captchaAnswer,
  }) async {
    if (otp == null ||
        securityQuestions == null ||
        captchaId == null ||
        captchaAnswer == null) {
      throw Exception(
        'Complete OTP, CAPTCHA, and security question '
        'verification before registering.',
      );
    }

    await verifyOtpAndRegister(
      email: email,
      otp: otp,
      fullName: fullName,
      password: password,
      securityQuestions: securityQuestions,
      captchaId: captchaId,
      captchaAnswer: captchaAnswer,
      role: role,
    );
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
      headers: {
        'Content-Type': 'application/json',
      },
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

    // Clear any previous account permissions.

    currentUserRole = null;
    _profileVerified = false;

    token = data['access_token'] as String;

    if (!isLoggedIn) {
      await logout();

      throw Exception(
        'Invalid or expired login session.',
      );
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _tokenKey,
      token!,
    );

    await _saveProfile(
      data['full_name'] as String?,
      data['email'] as String? ?? email,
      null,
    );

    // Retrieve the current role from PostgreSQL
    // through the backend's /auth/me endpoint.

    final profileLoaded = await refreshProfile();

    if (!profileLoaded || !isProfileVerified) {
      if (token != null) {
        await logout();
      }

      throw Exception(
        'Unable to verify account permissions. '
        'Please check the server and log in again.',
      );
    }

    onSessionChanged?.call();
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  String _errorMessage(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);

      if (decoded is Map) {
        final detail = decoded['detail'];

        if (detail is String) {
          return detail;
        }

        // Handle FastAPI validation error responses.

        if (detail is List) {
          final messages = detail
              .whereType<Map>()
              .map(
                (item) =>
                    item['msg']?.toString() ??
                    'Invalid input',
              )
              .join('\n');

          if (messages.isNotEmpty) {
            return messages;
          }
        }
      }
    } catch (_) {}

    return 'Request failed (${res.statusCode})';
  }
}