import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:venue_vendor_finder/data/models/review.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';

class ReviewService {
  static List<Review>? _cache;

  // JSON fallback (kung dili ma-abot ang backend)
  Future<List<Review>> _loadAll() async {
    if (_cache != null && _cache!.isNotEmpty) return _cache!;
    try {
      final raw = await rootBundle.loadString('assets/reviews.json');
      final list = jsonDecode(raw) as List;
      _cache = list.map((e) {
        final r = Review.fromJson(e as Map<String, dynamic>);
        _fallbackSentimentIfOffline(r);
        return r;
      }).toList();
      return _cache!;
    } catch (_) {
      return [];
    }
  }

  // Tawgon ang /sentiment/batch para sa mga reviews nga wala pay ML prediction
  Future<void> _predictMissingWithBackend(List<Review> reviews) async {
    final missing = reviews
        .where(
          (r) =>
              r.text.trim().isNotEmpty &&
              (r.predictedSentiment == null ||
                  r.predictedSentiment!.isEmpty ||
                  r.confidence == null ||
                  r.confidence! <= 0),
        )
        .toList();

    if (missing.isEmpty) return;

    try {
      final res = await http
          .post(
            Uri.parse('${AuthService.baseUrl}/sentiment/batch'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'texts': missing.map((r) => r.text).toList(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final preds = jsonDecode(res.body) as List;
        for (var i = 0; i < missing.length && i < preds.length; i++) {
          final p = preds[i] as Map<String, dynamic>;
          final label = (p['label'] as String?)?.toLowerCase();
          final conf = (p['confidence'] as num?)?.toDouble();
          if (label != null && label.isNotEmpty) {
            missing[i].predictedSentiment = label;
          }
          if (conf != null && conf > 0) {
            missing[i].confidence = conf;
          }
        }
      }
    } catch (_) {
      // Kung offline gyud, ayha pa mo-fallback sa ubos
    }

    for (final r in missing) {
      _fallbackSentimentIfOffline(r);
    }
  }

  // Reviews sa usa ka vendor/venue gikan sa database
  Future<List<Review>> reviewsFor(String entityType, String entityId) async {
    try {
      final uri = Uri.parse('${AuthService.baseUrl}/reviews').replace(
        queryParameters: {'entity_type': entityType, 'entity_id': entityId},
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final list = (jsonDecode(res.body) as List)
            .map((e) => Review.fromJson(e as Map<String, dynamic>))
            .toList();
        await _predictMissingWithBackend(list);
        return list;
      }
    } catch (_) {
      // mo-fallback sa JSON sa ubos
    }

    final all = await _loadAll();
    final mine = all
        .where((r) => r.entityType == entityType && r.entityId == entityId)
        .toList();
    for (final r in mine) {
      _fallbackSentimentIfOffline(r);
    }
    return mine;
  }

  // Tanan reviews para sa Analytics
  Future<List<Review>> allReviewsWithPredictions() async {
    List<Review> all = [];
    try {
      final res = await http
          .get(Uri.parse('${AuthService.baseUrl}/reviews/all'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        all = (jsonDecode(res.body) as List)
            .map((e) => Review.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        all = await _loadAll();
      }
    } catch (_) {
      all = await _loadAll();
    }

    for (final r in all) {
      _fallbackSentimentIfOffline(r);
    }

    _cache = all;
    return all;
  }

  /// Offline fallback RA kung wala gyuy sulod gikan sa backend ML model
  static void _fallbackSentimentIfOffline(Review r) {
    if (r.predictedSentiment == null || r.predictedSentiment!.isEmpty) {
      if (r.labeledSentiment.isNotEmpty) {
        r.predictedSentiment = r.labeledSentiment.toLowerCase();
      } else if (r.rating >= 4) {
        r.predictedSentiment = 'positive';
      } else if (r.rating == 3) {
        r.predictedSentiment = 'neutral';
      } else {
        r.predictedSentiment = 'negative';
      }
    }
  }

  // Isend ang bag-ong review (kinahanglan login)
  Future<Review> submitReview({
    required String entityType,
    required String entityId,
    required String text,
    required int rating,
    required String language,
  }) async {
    final token = AuthService.token;
    if (token == null || token.isEmpty) {
      throw Exception('Login first to submit a review.');
    }

    final res = await http
        .post(
          Uri.parse('${AuthService.baseUrl}/reviews'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'entity_type': entityType,
            'entity_id': entityId,
            'review_text': text,
            'rating': rating,
            'language': language,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode != 201 && res.statusCode != 200) {
      var msg = 'Failed (${res.statusCode})';
      try {
        final detail = jsonDecode(res.body)['detail'];
        if (detail is String) msg = detail;
      } catch (_) {}
      throw Exception(msg);
    }

    final newReview =
        Review.fromJson(jsonDecode(res.body) as Map<String, dynamic>);

    // I-update ang cache aron mo-reflect dayon ang bag-ong review
    _cache?.insert(0, newReview);

    return newReview;
  }
}