class Review {
  final String id;
  final String entityType; // 'vendor' o 'venue'
  final String entityId;
  final String text;
  final String language;
  final int rating;
  final String labeledSentiment; // label gikan sa reviews.json (synthetic)
  final bool isSynthetic;

  // Gikan sa ML model sa backend (o ma-fill via /sentiment/batch kung null)
  String? predictedSentiment;
  double? confidence;

  Review({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.text,
    required this.language,
    required this.rating,
    required this.labeledSentiment,
    required this.isSynthetic,
    this.predictedSentiment,
    this.confidence,
  });

  factory Review.fromJson(Map<String, dynamic> json) {
    final rawPredicted = json['predicted_sentiment'] as String?;
    return Review(
      id: json['review_id'].toString(),
      entityType: json['entity_type'] as String,
      entityId: json['entity_id'].toString(),
      text: json['review_text'] as String? ?? '',
      language: json['language'] as String? ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      labeledSentiment: json['sentiment'] as String? ?? 'neutral',
      isSynthetic: json['is_synthetic'] as bool? ?? true,
      predictedSentiment:
          (rawPredicted != null && rawPredicted.isNotEmpty)
              ? rawPredicted.toLowerCase()
              : null,
      confidence: (json['confidence'] as num?)?.toDouble(),
    );
  }
}
