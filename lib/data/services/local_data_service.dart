import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:venue_vendor_finder/data/models/vendor.dart';
import 'package:venue_vendor_finder/data/models/venue.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';

class LocalDataService {
  // ADMIN APPROVAL SYSTEM
  // Prevent outdated listings from appearing
  // in the directory and map.

  static const bool useFallbackAssets = false;

  // ==========================================
  // CHECK LOCAL SERVER HOST
  // ==========================================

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

  // ==========================================
  // CHECK SERVER IMAGE PATH
  // ==========================================

  static bool _isServerImagePath(String path) {
    return path.startsWith('/static/vendors/') ||
        path.startsWith('/static/venues/');
  }

  // ==========================================
  // CONVERT IMAGE URL TO RELATIVE PATH
  // ==========================================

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

  // ==========================================
  // DYNAMIC IMAGE URL RESOLVER
  // ==========================================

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

  // ==========================================
  // NORMALIZE LISTING IMAGE DATA
  // ==========================================

  static Map<String, dynamic> _normalizeListing(
    Map<String, dynamic> data,
  ) {
    final result = Map<String, dynamic>.from(data);

    result['image_url'] = resolveImageUrl(
      result['image_url']?.toString(),
    );

    return result;
  }

  // ==========================================
  // AUTHENTICATION HEADERS
  // ==========================================

  Map<String, String> _jsonHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };

    final token = AuthService.token;

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  // ==========================================
  // IMAGE UPLOAD
  // ==========================================

  Future<String> uploadImage({
    required List<int> bytes,
    required String filename,
    required String entityType,
  }) async {
    final uri = Uri.parse(
      '${AuthService.baseUrl}/upload-image',
    ).replace(
      queryParameters: {
        'entity_type': entityType,
      },
    );

    final request = http.MultipartRequest(
      'POST',
      uri,
    );

    final token = AuthService.token;

    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] =
          'Bearer $token';
    }

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename.isNotEmpty
            ? filename
            : '$entityType.jpg',
      ),
    );

    final streamed = await request.send().timeout(
      const Duration(seconds: 20),
    );

    final res = await http.Response.fromStream(
      streamed,
    ).timeout(
      const Duration(seconds: 20),
    );

    if (res.statusCode != 200 &&
        res.statusCode != 201) {
      String message =
          'Image upload failed (${res.statusCode})';

      try {
        final decoded = jsonDecode(res.body);

        if (decoded is Map &&
            decoded['detail'] != null) {
          message = decoded['detail'].toString();
        }
      } catch (_) {}

      throw Exception(message);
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

  // ==========================================
  // LOAD APPROVED VENDORS
  // ==========================================

  Future<List<Vendor>> loadVendors({
    String? category,
    String? query,
  }) async {
    try {
      final params = <String, String>{};

      if (category != null) {
        params['category'] = category;
      }

      if (query != null && query.isNotEmpty) {
        params['q'] = query;
      }

      final uri = Uri.parse(
        '${AuthService.baseUrl}/vendors',
      ).replace(
        queryParameters:
            params.isEmpty ? null : params,
      );

      // Backend returns approved and active vendors only.

      final list = await _getList(uri);

      return list
          .map(
            (e) => Vendor.fromJson(
              _normalizeListing(
                e as Map<String, dynamic>,
              ),
            ),
          )
          .toList();

    } catch (e) {
      // Do not display outdated asset data.

      if (!useFallbackAssets) rethrow;

      return _fallbackVendors();
    }
  }

  // ==========================================
  // SUBMIT VENDOR FOR ADMIN APPROVAL
  // ==========================================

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
    final uri = Uri.parse(
      '${AuthService.baseUrl}/vendors',
    );

    // Store portable image paths instead of fixed IPs.

    final relativeImagePath =
        toRelativeImagePath(imageUrl);

    final res = await http
        .post(
          uri,
          headers: _jsonHeaders(),
          body: jsonEncode({
            'business_name': businessName,
            'category': category,

            if (specialization != null &&
                specialization.isNotEmpty)
              'specialization': specialization,

            if (description != null &&
                description.isNotEmpty)
              'description': description,

            'city': city,
            'province': province,

            if (contactEmail != null &&
                contactEmail.isNotEmpty)
              'contact_email': contactEmail,

            if (contactNumber != null &&
                contactNumber.isNotEmpty)
              'contact_number': contactNumber,

            if (relativeImagePath != null &&
                relativeImagePath.isNotEmpty)
              'image_url': relativeImagePath,

            if (latitude != null)
              'latitude': latitude,

            if (longitude != null)
              'longitude': longitude,
          }),
        )
        .timeout(
          const Duration(seconds: 15),
        );

    if (res.statusCode != 200 &&
        res.statusCode != 201) {
      String message =
          'Failed to list business (${res.statusCode})';

      try {
        final decoded = jsonDecode(res.body);

        if (decoded is Map &&
            decoded['detail'] != null) {
          message = decoded['detail'].toString();
        }
      } catch (_) {}

      throw Exception(message);
    }

    // Backend automatically stores the submission
    // as pending approval and inactive.

    return Vendor.fromJson(
      _normalizeListing(
        jsonDecode(res.body) as Map<String, dynamic>,
      ),
    );
  }

  // ==========================================
  // LOAD APPROVED VENUES
  // ==========================================

  Future<List<Venue>> loadVenues({
    String? query,
  }) async {
    try {
      final params = <String, String>{};

      if (query != null && query.isNotEmpty) {
        params['q'] = query;
      }

      final uri = Uri.parse(
        '${AuthService.baseUrl}/venues',
      ).replace(
        queryParameters:
            params.isEmpty ? null : params,
      );

      // Backend returns approved and active venues only.

      final list = await _getList(uri);

      return list
          .map(
            (e) => Venue.fromJson(
              _normalizeListing(
                e as Map<String, dynamic>,
              ),
            ),
          )
          .toList();

    } catch (e) {
      // Do not display outdated asset data.

      if (!useFallbackAssets) rethrow;

      return _fallbackVenues();
    }
  }

  // ==========================================
  // SUBMIT VENUE FOR ADMIN APPROVAL
  // ==========================================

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
    final uri = Uri.parse(
      '${AuthService.baseUrl}/venues',
    );

    // Store portable image paths instead of fixed IPs.

    final relativeImagePath =
        toRelativeImagePath(imageUrl);

    final res = await http
        .post(
          uri,
          headers: _jsonHeaders(),
          body: jsonEncode({
            'name': name,
            'city': city,
            'province': province,

            if (address != null &&
                address.isNotEmpty)
              'address': address,

            'capacity': capacity,

            if (priceRange != null &&
                priceRange.isNotEmpty)
              'price_range': priceRange,

            'venue_types': venueTypes,

            if (description != null &&
                description.isNotEmpty)
              'description': description,

            if (contactNumber != null &&
                contactNumber.isNotEmpty)
              'contact_number': contactNumber,

            if (relativeImagePath != null &&
                relativeImagePath.isNotEmpty)
              'image_url': relativeImagePath,

            if (latitude != null)
              'latitude': latitude,

            if (longitude != null)
              'longitude': longitude,
          }),
        )
        .timeout(
          const Duration(seconds: 15),
        );

    if (res.statusCode != 200 &&
        res.statusCode != 201) {
      String message =
          'Failed to list venue (${res.statusCode})';

      try {
        final decoded = jsonDecode(res.body);

        if (decoded is Map &&
            decoded['detail'] != null) {
          message = decoded['detail'].toString();
        }
      } catch (_) {}

      throw Exception(message);
    }

    // Backend automatically stores the submission
    // as pending approval and inactive.

    return Venue.fromJson(
      _normalizeListing(
        jsonDecode(res.body) as Map<String, dynamic>,
      ),
    );
  }

  // ==========================================
  // GET DATA FROM BACKEND API
  // ==========================================

  Future<List<dynamic>> _getList(Uri uri) async {
    final res = await http.get(uri).timeout(
      const Duration(seconds: 15),
    );

    if (res.statusCode != 200) {
      throw Exception(
        'API error (${res.statusCode}) sa ${uri.path}',
      );
    }

    return jsonDecode(res.body) as List<dynamic>;
  }

  // ==========================================
  // ORIGINAL FALLBACK VENDOR ASSETS
  // ==========================================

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

  // ==========================================
  // ORIGINAL FALLBACK VENUE ASSETS
  // ==========================================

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