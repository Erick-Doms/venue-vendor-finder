import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import 'package:venue_vendor_finder/data/models/review.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';

class ReviewService {
  // ==========================================================
  // REVIEW CACHE
  // ==========================================================

  static List<Review>? _assetCache;

  static List<Review>? _serverCache;

  static String? _cacheServerUrl;

  static const Set<String> _validLanguages = {
    'Bisaya',
    'Tagalog',
    'English',
    'Mixed',
  };

  static const Set<String> _validSentiments = {
    'positive',
    'neutral',
    'negative',
  };

  // ==========================================================
  // ROLE-BASED ACCESS CONTROL
  //
  // All users can read public reviews.
  // Only authenticated Customer accounts can submit reviews.
  // ==========================================================

  static bool get canSubmitReview =>
      AuthService.canWriteReviews;

  // ==========================================================
  // CHECK CUSTOMER SESSION
  // ==========================================================

  void _requireCustomer() {
    if (!AuthService.isLoggedIn) {
      throw Exception(
        'Please log in before submitting a review.',
      );
    }

    if (!AuthService.isProfileVerified) {
      throw Exception(
        'Unable to verify account permissions. '
        'Please refresh your profile or log in again.',
      );
    }

    if (!AuthService.isCustomer) {
      throw Exception(
        'Only Customer accounts can submit ratings and reviews.',
      );
    }
  }

  // ==========================================================
  // OFFLINE JSON FALLBACK
  // ==========================================================

  Future<List<Review>> _loadAll() async {
    final currentUrl = AuthService.baseUrl;

    // Use cached backend reviews only from the same server.

    if (_cacheServerUrl == currentUrl &&
        _serverCache != null) {
      return List<Review>.from(_serverCache!);
    }

    // Otherwise, use the original bundled review dataset.

    if (_assetCache != null) {
      return List<Review>.from(_assetCache!);
    }

    try {
      final raw = await rootBundle.loadString(
        'assets/reviews.json',
      );

      final list = jsonDecode(raw) as List;

      _assetCache = list
          .map(
            (e) => Review.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList();

      return List<Review>.from(_assetCache!);
    } catch (_) {
      return <Review>[];
    }
  }

  // ==========================================================
  // CHECK EXISTING ML PREDICTIONS
  // ==========================================================

  bool _hasValidPrediction(Review review) {
    final label = (
      review.predictedSentiment ?? ''
    ).trim().toLowerCase();

    return _validSentiments.contains(label);
  }

  bool _hasValidConfidence(Review review) {
    final confidence = review.confidence;

    return confidence != null &&
        confidence.isFinite &&
        confidence >= 0 &&
        confidence <= 1;
  }

  // ==========================================================
  // PREDICT MISSING REVIEWS USING BACKEND ML MODEL
  //
  // Process batches of up to 200 reviews.
  //
  // Do not replace missing AI predictions with star ratings
  // or ground-truth sentiment labels.
  // ==========================================================

  Future<void> _predictMissingWithBackend(
    List<Review> reviews, {
    required String serverUrl,
  }) async {
    final missing = reviews
        .where(
          (review) =>
              review.text.trim().isNotEmpty &&
              (
                !_hasValidPrediction(review) ||
                !_hasValidConfidence(review)
              ),
        )
        .toList();

    if (missing.isEmpty) return;

    const batchSize = 200;

    for (
      int start = 0;
      start < missing.length;
      start += batchSize
    ) {
      if (AuthService.baseUrl != serverUrl) {
        return;
      }

      final end = start + batchSize < missing.length
          ? start + batchSize
          : missing.length;

      final batch = missing.sublist(
        start,
        end,
      );

      try {
        final res = await http
            .post(
              Uri.parse(
                '$serverUrl/sentiment/batch',
              ),
              headers: {
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'texts': batch
                    .map((review) => review.text)
                    .toList(),
              }),
            )
            .timeout(
              const Duration(seconds: 30),
            );

        if (AuthService.baseUrl != serverUrl) {
          return;
        }

        if (res.statusCode != 200) {
          return;
        }

        final decoded = jsonDecode(res.body);

        if (decoded is! List) {
          return;
        }

        for (
          int i = 0;
          i < batch.length && i < decoded.length;
          i++
        ) {
          final prediction = decoded[i];

          if (prediction is! Map) {
            continue;
          }

          final label = (
            prediction['label'] ?? ''
          ).toString().trim().toLowerCase();

          final rawConfidence =
              prediction['confidence'];

          final confidence = rawConfidence is num
              ? rawConfidence.toDouble()
              : null;

          if (_validSentiments.contains(label) &&
              confidence != null &&
              confidence.isFinite &&
              confidence >= 0 &&
              confidence <= 1) {
            batch[i].predictedSentiment = label;

            batch[i].confidence = confidence;
          }
        }
      } catch (_) {
        // Keep any existing predictions.
        // Missing predictions remain unclassified.

        return;
      }
    }
  }

  // ==========================================================
  // FETCH REVIEWS FOR A SPECIFIC VENDOR OR VENUE
  //
  // Public read-only endpoint.
  // ==========================================================

  Future<List<Review>> reviewsFor(
    String entityType,
    String entityId,
  ) async {
    final serverUrl = AuthService.baseUrl;

    try {
      final uri = Uri.parse(
        '$serverUrl/reviews',
      ).replace(
        queryParameters: {
          'entity_type': entityType,
          'entity_id': entityId,
        },
      );

      final res = await http
          .get(uri)
          .timeout(
            const Duration(seconds: 8),
          );

      if (res.statusCode == 200 &&
          AuthService.baseUrl == serverUrl) {
        final list = (
          jsonDecode(res.body) as List
        ).map(
          (e) => Review.fromJson(
            e as Map<String, dynamic>,
          ),
        ).toList();

        await _predictMissingWithBackend(
          list,
          serverUrl: serverUrl,
        );

        if (AuthService.baseUrl == serverUrl) {
          return list;
        }

        return <Review>[];
      }

      // Do not restore cached reviews after an explicit
      // access restriction or missing-listing response.

      if (res.statusCode == 401 ||
          res.statusCode == 403 ||
          res.statusCode == 404) {
        return <Review>[];
      }
    } catch (_) {
      // Backend unavailable.
      // Continue with the offline dataset.
    }

    if (AuthService.baseUrl != serverUrl) {
      return <Review>[];
    }

    final all = await _loadAll();

    if (AuthService.baseUrl != serverUrl) {
      return <Review>[];
    }

    return all
        .where(
          (review) =>
              review.entityType == entityType &&
              review.entityId == entityId,
        )
        .toList();
  }

  // ==========================================================
  // FETCH ALL REVIEWS FOR ANALYTICS
  //
  // Retain predictions saved in PostgreSQL.
  // ==========================================================

  Future<List<Review>> allReviewsWithPredictions() async {
    final serverUrl = AuthService.baseUrl;

    try {
      final res = await http
          .get(
            Uri.parse(
              '$serverUrl/reviews/all',
            ),
          )
          .timeout(
            const Duration(seconds: 10),
          );

      if (res.statusCode == 200 &&
          AuthService.baseUrl == serverUrl) {
        final all = (
          jsonDecode(res.body) as List
        ).map(
          (e) => Review.fromJson(
            e as Map<String, dynamic>,
          ),
        ).toList();

        _serverCache = List<Review>.from(all);

        _cacheServerUrl = serverUrl;

        return all;
      }

      if (res.statusCode == 401 ||
          res.statusCode == 403) {
        return <Review>[];
      }
    } catch (_) {
      // Continue with the offline dataset.
    }

    if (AuthService.baseUrl != serverUrl) {
      return <Review>[];
    }

    final all = await _loadAll();

    if (AuthService.baseUrl != serverUrl) {
      return <Review>[];
    }

    return all;
  }

  // ==========================================================
  // CLEAR BACKEND REVIEW CACHE
  // ==========================================================

  static void clearCache() {
    _serverCache = null;

    _cacheServerUrl = null;
  }

  // ==========================================================
  // API ERROR MESSAGE HANDLER
  // ==========================================================

  String _errorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(
        response.body,
      );

      if (decoded is Map) {
        final detail = decoded['detail'];

        if (detail is String &&
            detail.trim().isNotEmpty) {
          return detail;
        }

        if (detail is List) {
          final errors = detail
              .whereType<Map>()
              .map(
                (item) =>
                    item['msg']?.toString() ??
                    'Invalid review input.',
              )
              .join('\n');

          if (errors.isNotEmpty) {
            return errors;
          }
        }
      }
    } catch (_) {
      // Use the default status-based message.
    }

    if (response.statusCode == 401) {
      return 'Your session has expired. '
          'Please log in again.';
    }

    if (response.statusCode == 403) {
      return 'You do not have permission '
          'to submit this review.';
    }

    if (response.statusCode == 404) {
      return 'This venue or vendor is no longer available.';
    }

    return 'Failed to submit review '
        '(${response.statusCode}).';
  }

  // ==========================================================
  // SUBMIT CUSTOMER REVIEW
  //
  // RBAC enforced before sending the request.
  // Backend performs final authorization and ML prediction.
  // ==========================================================

  Future<Review> submitReview({
    required String entityType,
    required String entityId,
    required String text,
    required int rating,
    required String language,
  }) async {
    // Customer-only access.

    _requireCustomer();

    final sessionToken = AuthService.token!;

    final serverUrl = AuthService.baseUrl;

    final cleanEntityType =
        entityType.trim().toLowerCase();

    final cleanEntityId =
        entityId.trim();

    final cleanText =
        text.trim();

    final cleanLanguage =
        language.trim();

    // ======================================================
    // VALIDATE ENTITY TYPE
    // ======================================================

    if (cleanEntityType != 'vendor' &&
        cleanEntityType != 'venue') {
      throw Exception(
        'Invalid listing type.',
      );
    }

    if (cleanEntityId.length < 3 ||
        cleanEntityId.length > 10) {
      throw Exception(
        'Invalid listing ID.',
      );
    }

    // ======================================================
    // VALIDATE REVIEW TEXT
    // ======================================================

    if (cleanText.length < 3) {
      throw Exception(
        'Please write at least 3 characters.',
      );
    }

    if (cleanText.length > 2000) {
      throw Exception(
        'Maximum of 2000 characters.',
      );
    }

    // ======================================================
    // VALIDATE STAR RATING
    // ======================================================

    if (rating < 1 || rating > 5) {
      throw Exception(
        'Please select a valid rating from 1 to 5.',
      );
    }

    // ======================================================
    // VALIDATE REVIEW LANGUAGE
    // ======================================================

    if (!_validLanguages.contains(cleanLanguage)) {
      throw Exception(
        'Please select Bisaya, Tagalog, English, or Mixed.',
      );
    }

    // ======================================================
    // SEND AUTHENTICATED REVIEW REQUEST
    // ======================================================

    final res = await http
        .post(
          Uri.parse(
            '$serverUrl/reviews',
          ),
          headers: {
            'Content-Type': 'application/json',

            'Authorization':
                'Bearer $sessionToken',
          },
          body: jsonEncode({
            'entity_type': cleanEntityType,

            'entity_id': cleanEntityId,

            'review_text': cleanText,

            'rating': rating,

            'language': cleanLanguage,
          }),
        )
        .timeout(
          const Duration(seconds: 60),
        );

    // Do not return old account data if the session changed.

    if (AuthService.token != sessionToken ||
        AuthService.baseUrl != serverUrl ||
        !AuthService.canWriteReviews) {
      throw Exception(
        'Your account session has changed. '
        'Refresh the reviews before submitting again.',
      );
    }

    // ======================================================
    // BACKEND AUTHORIZATION AND RESPONSE
    // ======================================================

    if (res.statusCode != 201 &&
        res.statusCode != 200) {
      throw Exception(
        _errorMessage(res),
      );
    }

    final newReview = Review.fromJson(
      jsonDecode(res.body)
          as Map<String, dynamic>,
    );

    // ======================================================
    // UPDATE CACHE AFTER SUCCESSFUL SUBMISSION
    // ======================================================

    if (_cacheServerUrl == serverUrl &&
        _serverCache != null) {
      _serverCache!.insert(
        0,
        newReview,
      );
    }

    return newReview;
  }
}