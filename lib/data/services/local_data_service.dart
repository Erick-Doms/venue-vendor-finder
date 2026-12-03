import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import 'package:venue_vendor_finder/data/models/vendor.dart';
import 'package:venue_vendor_finder/data/models/venue.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';

class LocalDataService {
  // ==========================================================
  // ADMIN APPROVAL SYSTEM
  //
  // Prevent outdated listings from appearing
  // in the directory and map.
  // ==========================================================

  static const bool useFallbackAssets = false;

  // ==========================================================
  // ROLE-BASED ACCESS CONTROL
  // ==========================================================

  static bool get canSubmitVendor =>
      AuthService.canAddVendor;

  static bool get canSubmitVenue =>
      AuthService.canAddVenue;

  // ==========================================================
  // VALIDATE OWNER PERMISSIONS
  // ==========================================================

  void _requireOwner(String entityType) {
    if (entityType != 'vendor' &&
        entityType != 'venue') {
      throw Exception(
        'Invalid listing type.',
      );
    }

    if (!AuthService.isLoggedIn) {
      throw Exception(
        'Please log in before submitting a listing.',
      );
    }

    if (!AuthService.isProfileVerified) {
      throw Exception(
        'Unable to verify account permissions. '
        'Please refresh your profile or log in again.',
      );
    }

    if (entityType == 'vendor' &&
        !AuthService.canAddVendor) {
      throw Exception(
        'Only Vendor Owner accounts '
        'can submit vendor businesses.',
      );
    }

    if (entityType == 'venue' &&
        !AuthService.canAddVenue) {
      throw Exception(
        'Only Venue Owner accounts '
        'can submit event venues.',
      );
    }
  }

  // ==========================================================
  // VALIDATE CURRENT SESSION
  //
  // Prevent returning data from a previous account
  // or a different backend server.
  // ==========================================================

  void _validateSession({
    required String token,
    required String serverUrl,
    required String entityType,
  }) {
    if (AuthService.token != token ||
        AuthService.baseUrl != serverUrl) {
      throw Exception(
        'Your account session or server has changed. '
        'Refresh your listings before trying again.',
      );
    }

    _requireOwner(entityType);
  }

  // ==========================================================
  // CHECK LOCAL SERVER HOST
  // ==========================================================

  static bool _isLocalHost(String host) {
    final cleanHost = host.toLowerCase();

    if (cleanHost == 'localhost' ||
        cleanHost == '::1' ||
        cleanHost == '0.0.0.0') {
      return true;
    }

    final currentHost =
        Uri.parse(AuthService.baseUrl).host.toLowerCase();

    if (cleanHost == currentHost) {
      return true;
    }

    final parts = cleanHost.split('.');

    if (parts.length != 4) {
      return false;
    }

    final numbers = parts.map(int.tryParse).toList();

    if (numbers.any(
      (number) =>
          number == null ||
          number < 0 ||
          number > 255,
    )) {
      return false;
    }

    final first = numbers[0]!;
    final second = numbers[1]!;

    return first == 127 ||
        first == 10 ||
        (first == 192 && second == 168) ||
        (first == 172 &&
            second >= 16 &&
            second <= 31);
  }

  // ==========================================================
  // CHECK SERVER IMAGE PATH
  // ==========================================================

  static bool _isServerImagePath(String path) {
    return path.startsWith('/static/vendors/') ||
        path.startsWith('/static/venues/');
  }

  // ==========================================================
  // CONVERT IMAGE URL TO RELATIVE PATH
  // ==========================================================

  static String? toRelativeImagePath(String? rawUrl) {
    final trimmed = (rawUrl ?? '').trim();

    if (trimmed.isEmpty) {
      return null;
    }

    // Already using a relative server image path.

    if (_isServerImagePath(trimmed)) {
      return trimmed;
    }

    // Handle paths without a leading slash.

    if (trimmed.startsWith('static/vendors/') ||
        trimmed.startsWith('static/venues/')) {
      return '/$trimmed';
    }

    final uri = Uri.tryParse(trimmed);

    if (uri == null) {
      return trimmed;
    }

    // Convert old localhost and private IP URLs
    // into portable relative image paths.

    if ((uri.scheme == 'http' ||
            uri.scheme == 'https') &&
        _isLocalHost(uri.host) &&
        _isServerImagePath(uri.path)) {
      return uri.path +
          (uri.hasQuery ? '?${uri.query}' : '') +
          (uri.hasFragment ? '#${uri.fragment}' : '');
    }

    // Keep external image URLs unchanged.

    return trimmed;
  }

  // ==========================================================
  // DYNAMIC IMAGE URL RESOLVER
  // ==========================================================

  static String? resolveImageUrl(String? rawUrl) {
    final path = toRelativeImagePath(rawUrl);

    if (path == null || path.isEmpty) {
      return null;
    }

    final baseUrl = AuthService.baseUrl.replaceFirst(
      RegExp(r'/+$'),
      '',
    );

    // Attach the current backend address.

    if (path.startsWith('/') &&
        !path.startsWith('//')) {
      return '$baseUrl$path';
    }

    // Handle protocol-relative external URLs.

    if (path.startsWith('//')) {
      return '${Uri.parse(baseUrl).scheme}:$path';
    }

    return path;
  }

  // ==========================================================
  // NORMALIZE LISTING IMAGE DATA
  // ==========================================================

  static Map<String, dynamic> _normalizeListing(
    Map<String, dynamic> data,
  ) {
    final result = Map<String, dynamic>.from(data);

    result['image_url'] = resolveImageUrl(
      result['image_url']?.toString(),
    );

    return result;
  }

  // ==========================================================
  // AUTHENTICATION HEADERS
  // ==========================================================

  Map<String, String> _jsonHeaders(String token) {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // ==========================================================
  // BACKEND ERROR MESSAGE HANDLER
  // ==========================================================

  String _getErrorMessage(
    http.Response response,
    String fallback,
  ) {
    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map) {
        final detail = decoded['detail'];

        if (detail is String &&
            detail.trim().isNotEmpty) {
          return detail;
        }

        // FastAPI validation errors.

        if (detail is List) {
          final messages = detail
              .whereType<Map>()
              .map(
                (item) =>
                    item['msg']?.toString() ??
                    'Invalid input.',
              )
              .join('\n');

          if (messages.isNotEmpty) {
            return messages;
          }
        }
      }
    } catch (_) {
      // Continue with the default message.
    }

    if (response.statusCode == 401) {
      return 'Your session has expired. '
          'Please log in again.';
    }

    if (response.statusCode == 403) {
      return 'Your account does not have '
          'permission to perform this action.';
    }

    if (response.statusCode == 413) {
      return 'The selected image is too large.';
    }

    if (response.statusCode == 422) {
      return 'Invalid submission details. '
          'Please check the form.';
    }

    return '$fallback (${response.statusCode})';
  }

  // ==========================================================
  // IMAGE UPLOAD
  //
  // Vendor Owner: vendor images only.
  // Venue Owner: venue images only.
  // ==========================================================

  Future<String> uploadImage({
    required List<int> bytes,
    required String filename,
    required String entityType,
  }) async {
    final cleanEntityType =
        entityType.trim().toLowerCase();

    // RBAC: Verify account before uploading an image.

    _requireOwner(cleanEntityType);

    final sessionToken = AuthService.token!;
    final serverUrl = AuthService.baseUrl;

    if (bytes.isEmpty) {
      throw Exception(
        'The selected image is empty.',
      );
    }

    final cleanFilename = filename.trim();

    final uploadFilename = cleanFilename.isNotEmpty
        ? cleanFilename
        : '$cleanEntityType.jpg';

    // Supported backend image extensions.

    final lowerFilename =
        uploadFilename.toLowerCase();

    final supportedImage =
        lowerFilename.endsWith('.jpg') ||
        lowerFilename.endsWith('.jpeg') ||
        lowerFilename.endsWith('.png') ||
        lowerFilename.endsWith('.webp');

    if (!supportedImage) {
      throw Exception(
        'Unsupported image format. '
        'Please select a JPG, JPEG, PNG, or WEBP image.',
      );
    }

    final uri = Uri.parse(
      '$serverUrl/upload-image',
    ).replace(
      queryParameters: {
        'entity_type': cleanEntityType,
      },
    );

    final request = http.MultipartRequest(
      'POST',
      uri,
    );

    // Always send the authorized owner token.

    request.headers['Authorization'] =
        'Bearer $sessionToken';

    request.headers['Accept'] =
        'application/json';

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: uploadFilename,
      ),
    );

    // Verify the session before sending.

    _validateSession(
      token: sessionToken,
      serverUrl: serverUrl,
      entityType: cleanEntityType,
    );

    final streamed = await request.send().timeout(
      const Duration(seconds: 30),
    );

    final res = await http.Response.fromStream(
      streamed,
    ).timeout(
      const Duration(seconds: 30),
    );

    // Do not continue if the session changed.

    _validateSession(
      token: sessionToken,
      serverUrl: serverUrl,
      entityType: cleanEntityType,
    );

    if (res.statusCode != 200 &&
        res.statusCode != 201) {
      throw Exception(
        _getErrorMessage(
          res,
          'Image upload failed',
        ),
      );
    }

    final decoded =
        jsonDecode(res.body) as Map<String, dynamic>;

    final url = resolveImageUrl(
      decoded['image_url']?.toString(),
    );

    if (url == null || url.isEmpty) {
      throw Exception(
        'Server did not return an image URL.',
      );
    }

    // Return a display-ready URL for image previews.

    return url;
  }

  // ==========================================================
  // LOAD APPROVED VENDORS
  //
  // Public read-only access.
  // Available to all account types and guests.
  // ==========================================================

  Future<List<Vendor>> loadVendors({
    String? category,
    String? query,
  }) async {
    final serverUrl = AuthService.baseUrl;

    try {
      final params = <String, String>{};

      if (category != null &&
          category.trim().isNotEmpty) {
        params['category'] = category.trim();
      }

      if (query != null &&
          query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }

      final uri = Uri.parse(
        '$serverUrl/vendors',
      ).replace(
        queryParameters:
            params.isEmpty ? null : params,
      );

      // Backend returns approved and active vendors only.

      final list = await _getList(uri);

      // Prevent old server data from appearing.

      if (AuthService.baseUrl != serverUrl) {
        throw Exception(
          'Server connection changed. '
          'Please refresh the vendor directory.',
        );
      }

      return list
          .map(
            (e) => Vendor.fromJson(
              _normalizeListing(
                e as Map<String, dynamic>,
              ),
            ),
          )
          .toList();
    } catch (_) {
      // Do not display outdated asset data.

      if (AuthService.baseUrl != serverUrl ||
          !useFallbackAssets) {
        rethrow;
      }

      return _fallbackVendors();
    }
  }

  // ==========================================================
  // SUBMIT VENDOR FOR ADMIN APPROVAL
  //
  // RBAC: Vendor Owner accounts only.
  // ==========================================================

  Future<Vendor> createVendor({
    required String businessName,
    required String category,
    String? specialization,
    String? description,
    required String city,
    required String province,
    String? contactEmail,
    String? contactNumber,
    String? imageUrl,
    double? latitude,
    double? longitude,
  }) async {
    // RBAC: Block all unauthorized accounts.

    _requireOwner('vendor');

    final sessionToken = AuthService.token!;
    final serverUrl = AuthService.baseUrl;

    final cleanName = businessName.trim();

    final cleanCategory = category.trim();

    final cleanCity = city.trim();

    final cleanProvince = province.trim();

    // ======================================================
    // INPUT VALIDATION
    // ======================================================

    if (cleanName.length < 2) {
      throw Exception(
        'Please enter a valid business name.',
      );
    }

    if (cleanCategory.isEmpty) {
      throw Exception(
        'Please select a business category.',
      );
    }

    if (cleanCity.isEmpty ||
        cleanProvince.isEmpty) {
      throw Exception(
        'Please select a valid business location.',
      );
    }

    _validateCoordinates(
      latitude,
      longitude,
    );

    final uri = Uri.parse(
      '$serverUrl/vendors',
    );

    // Store portable image paths instead of fixed IPs.

    final relativeImagePath =
        toRelativeImagePath(imageUrl);

    final body = <String, dynamic>{
      'business_name': cleanName,

      'category': cleanCategory,

      if (specialization != null &&
          specialization.trim().isNotEmpty)
        'specialization': specialization.trim(),

      if (description != null &&
          description.trim().isNotEmpty)
        'description': description.trim(),

      'city': cleanCity,

      'province': cleanProvince,

      if (contactEmail != null &&
          contactEmail.trim().isNotEmpty)
        'contact_email': contactEmail.trim(),

      if (contactNumber != null &&
          contactNumber.trim().isNotEmpty)
        'contact_number': contactNumber.trim(),

      if (relativeImagePath != null &&
          relativeImagePath.isNotEmpty)
        'image_url': relativeImagePath,

      'latitude': ?latitude,

      'longitude': ?longitude,
    };

    // ======================================================
    // AUTHENTICATED VENDOR SUBMISSION
    // ======================================================

    _validateSession(
      token: sessionToken,
      serverUrl: serverUrl,
      entityType: 'vendor',
    );

    final res = await http
        .post(
          uri,
          headers: _jsonHeaders(sessionToken),
          body: jsonEncode(body),
        )
        .timeout(
          const Duration(seconds: 30),
        );

    _validateSession(
      token: sessionToken,
      serverUrl: serverUrl,
      entityType: 'vendor',
    );

    if (res.statusCode != 200 &&
        res.statusCode != 201) {
      throw Exception(
        _getErrorMessage(
          res,
          'Failed to list business',
        ),
      );
    }

    // ======================================================
    // BACKEND ADMIN APPROVAL SYSTEM
    //
    // The backend automatically assigns:
    //
    // submitted_by_user_id = current user's ID
    // approval_status = pending
    // is_active = false
    //
    // Never accept ownership or approval status
    // directly from the frontend.
    // ======================================================

    return Vendor.fromJson(
      _normalizeListing(
        jsonDecode(res.body) as Map<String, dynamic>,
      ),
    );
  }

  // ==========================================================
  // LOAD APPROVED VENUES
  //
  // Public read-only access.
  // Available to all account types and guests.
  // ==========================================================

  Future<List<Venue>> loadVenues({
    String? query,
  }) async {
    final serverUrl = AuthService.baseUrl;

    try {
      final params = <String, String>{};

      if (query != null &&
          query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }

      final uri = Uri.parse(
        '$serverUrl/venues',
      ).replace(
        queryParameters:
            params.isEmpty ? null : params,
      );

      // Backend returns approved and active venues only.

      final list = await _getList(uri);

      if (AuthService.baseUrl != serverUrl) {
        throw Exception(
          'Server connection changed. '
          'Please refresh the venue directory.',
        );
      }

      return list
          .map(
            (e) => Venue.fromJson(
              _normalizeListing(
                e as Map<String, dynamic>,
              ),
            ),
          )
          .toList();
    } catch (_) {
      // Do not display outdated asset data.

      if (AuthService.baseUrl != serverUrl ||
          !useFallbackAssets) {
        rethrow;
      }

      return _fallbackVenues();
    }
  }

  // ==========================================================
  // SUBMIT VENUE FOR ADMIN APPROVAL
  //
  // RBAC: Venue Owner accounts only.
  // ==========================================================

  Future<Venue> createVenue({
    required String name,
    required String city,
    required String province,
    String? address,
    int capacity = 50,
    String? priceRange,
    List<String> venueTypes = const ['Events'],
    String? description,
    String? contactNumber,
    String? imageUrl,
    double? latitude,
    double? longitude,
  }) async {
    // RBAC: Block unauthorized venue submissions.

    _requireOwner('venue');

    final sessionToken = AuthService.token!;
    final serverUrl = AuthService.baseUrl;

    final cleanName = name.trim();

    final cleanCity = city.trim();

    final cleanProvince = province.trim();

    // ======================================================
    // INPUT VALIDATION
    // ======================================================

    if (cleanName.length < 2) {
      throw Exception(
        'Please enter a valid venue name.',
      );
    }

    if (cleanCity.isEmpty ||
        cleanProvince.isEmpty) {
      throw Exception(
        'Please select a valid venue location.',
      );
    }

    if (capacity < 1) {
      throw Exception(
        'Venue capacity must be at least 1 person.',
      );
    }

    final cleanVenueTypes = venueTypes
        .map((type) => type.trim())
        .where((type) => type.isNotEmpty)
        .toSet()
        .toList();

    if (cleanVenueTypes.isEmpty) {
      throw Exception(
        'Please select at least one venue type.',
      );
    }

    _validateCoordinates(
      latitude,
      longitude,
    );

    final uri = Uri.parse(
      '$serverUrl/venues',
    );

    // Store portable image paths instead of fixed IPs.

    final relativeImagePath =
        toRelativeImagePath(imageUrl);

    final body = <String, dynamic>{
      'name': cleanName,

      'city': cleanCity,

      'province': cleanProvince,

      if (address != null &&
          address.trim().isNotEmpty)
        'address': address.trim(),

      'capacity': capacity,

      if (priceRange != null &&
          priceRange.trim().isNotEmpty)
        'price_range': priceRange.trim(),

      'venue_types': cleanVenueTypes,

      if (description != null &&
          description.trim().isNotEmpty)
        'description': description.trim(),

      if (contactNumber != null &&
          contactNumber.trim().isNotEmpty)
        'contact_number': contactNumber.trim(),

      if (relativeImagePath != null &&
          relativeImagePath.isNotEmpty)
        'image_url': relativeImagePath,

      'latitude': ?latitude,

      'longitude': ?longitude,
    };

    // ======================================================
    // AUTHENTICATED VENUE SUBMISSION
    // ======================================================

    _validateSession(
      token: sessionToken,
      serverUrl: serverUrl,
      entityType: 'venue',
    );

    final res = await http
        .post(
          uri,
          headers: _jsonHeaders(sessionToken),
          body: jsonEncode(body),
        )
        .timeout(
          const Duration(seconds: 30),
        );

    _validateSession(
      token: sessionToken,
      serverUrl: serverUrl,
      entityType: 'venue',
    );

    if (res.statusCode != 200 &&
        res.statusCode != 201) {
      throw Exception(
        _getErrorMessage(
          res,
          'Failed to list venue',
        ),
      );
    }

    // ======================================================
    // BACKEND ADMIN APPROVAL SYSTEM
    //
    // The backend assigns ownership using the
    // authenticated account.
    //
    // The listing remains pending and inactive
    // until approved by the administrator.
    // ======================================================

    return Venue.fromJson(
      _normalizeListing(
        jsonDecode(res.body) as Map<String, dynamic>,
      ),
    );
  }

  // ==========================================================
  // VALIDATE MAP COORDINATES
  //
  // Exact map location remains optional.
  // ==========================================================

  void _validateCoordinates(
    double? latitude,
    double? longitude,
  ) {
    // Both coordinates must be provided together.

    if ((latitude == null) != (longitude == null)) {
      throw Exception(
        'Please provide both latitude and longitude.',
      );
    }

    if (latitude != null) {
      if (!latitude.isFinite ||
          latitude < -90 ||
          latitude > 90) {
        throw Exception(
          'Invalid latitude.',
        );
      }
    }

    if (longitude != null) {
      if (!longitude.isFinite ||
          longitude < -180 ||
          longitude > 180) {
        throw Exception(
          'Invalid longitude.',
        );
      }
    }
  }

  // ==========================================================
  // GET DATA FROM BACKEND API
  //
  // Public directory requests do not require login.
  // ==========================================================

  Future<List<dynamic>> _getList(Uri uri) async {
    final res = await http
        .get(
          uri,
          headers: {
            'Accept': 'application/json',
          },
        )
        .timeout(
          const Duration(seconds: 15),
        );

    if (res.statusCode != 200) {
      throw Exception(
        _getErrorMessage(
          res,
          'API error sa ${uri.path}',
        ),
      );
    }

    final decoded = jsonDecode(res.body);

    if (decoded is! List) {
      throw Exception(
        'Invalid API response sa ${uri.path}.',
      );
    }

    return decoded;
  }

  // ==========================================================
  // ORIGINAL FALLBACK VENDOR ASSETS
  //
  // Disabled by default to preserve admin approval
  // and prevent outdated listings from appearing.
  // ==========================================================

  Future<List<Vendor>> _fallbackVendors() async {
    final raw = await rootBundle.loadString(
      'assets/vendors.json',
    );

    final list = jsonDecode(raw) as List;

    return list
        .map(
          (e) => Vendor.fromJson(
            _normalizeListing(
              e as Map<String, dynamic>,
            ),
          ),
        )
        .toList();
  }

  // ==========================================================
  // ORIGINAL FALLBACK VENUE ASSETS
  // ==========================================================

  Future<List<Venue>> _fallbackVenues() async {
    final raw = await rootBundle.loadString(
      'assets/venues.json',
    );

    final list = jsonDecode(raw) as List;

    return list
        .map(
          (e) => Venue.fromJson(
            _normalizeListing(
              e as Map<String, dynamic>,
            ),
          ),
        )
        .toList();
  }
}