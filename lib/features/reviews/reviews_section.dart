import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/core/widgets/sentiment_badge.dart';
import 'package:venue_vendor_finder/data/models/review.dart';
import 'package:venue_vendor_finder/data/services/review_service.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';

import 'write_review_sheet.dart';

// ============================================================
// SENTIMENT DISPLAY HELPERS
// ============================================================

String _sentimentKey(String? sentiment) {
  final value = (sentiment ?? '').trim().toLowerCase();

  if (value == 'positive' ||
      value == 'neutral' ||
      value == 'negative') {
    return value;
  }

  return 'unclassified';
}

Color _sentimentColor(String sentiment) {
  switch (sentiment) {
    case 'positive':
      return AppTheme.success;
    case 'neutral':
      return const Color(0xFF64748B);
    case 'negative':
      return AppTheme.danger;
    default:
      return const Color(0xFF94A3B8);
  }
}

// ============================================================
// MAIN REVIEWS SECTION
// Used by Vendor and Venue Detail Screens.
// ============================================================

class ReviewsSection extends StatefulWidget {
  final String entityType;
  final String entityId;

  const ReviewsSection({
    super.key,
    required this.entityType,
    required this.entityId,
  });

  @override
  State<ReviewsSection> createState() =>
      _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  late Future<List<Review>> _future;

  bool _openingDialog = false;

  // ==========================================================
  // ROLE-BASED ACCESS CONTROL
  //
  // Only customers can write reviews.
  // Owners, administrators and guests can read reviews.
  // ==========================================================

  bool get _canWriteReview =>
      AuthService.canWriteReviews;

  @override
  void initState() {
    super.initState();

    _future = ReviewService().reviewsFor(
      widget.entityType,
      widget.entityId,
    );
  }

  @override
  void didUpdateWidget(covariant ReviewsSection oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.entityId != widget.entityId ||
        oldWidget.entityType != widget.entityType) {
      _future = ReviewService().reviewsFor(
        widget.entityType,
        widget.entityId,
      );
    }
  }

  // ==========================================================
  // LOAD REVIEWS
  // ==========================================================

  void _loadReviews() {
    if (!mounted) return;

    setState(() {
      _future = ReviewService().reviewsFor(
        widget.entityType,
        widget.entityId,
      );
    });
  }

  // ==========================================================
  // CUSTOMER-ONLY REVIEW FORM
  // ==========================================================

  Future<void> _openWriteReviewDialog() async {
    if (_openingDialog) return;

    // RBAC: Prevent unauthorized users from opening the form.
    if (!_canWriteReview) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Only Customer accounts can submit ratings and reviews.',
          ),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }

    final sessionToken = AuthService.token;
    final sessionUrl = AuthService.baseUrl;
    final entityType = widget.entityType;
    final entityId = widget.entityId;

    setState(() {
      _openingDialog = true;
    });

    try {
      final created = await showWriteReviewSheet(
        context,
        entityType: entityType,
        entityId: entityId,
      );

      if (!mounted) return;

      // Ignore results belonging to an old account or entity.
      if (AuthService.token != sessionToken ||
          AuthService.baseUrl != sessionUrl ||
          !_canWriteReview ||
          widget.entityType != entityType ||
          widget.entityId != entityId) {
        return;
      }

      if (created == null) return;

      _loadReviews();

      final prediction = _sentimentKey(
        created.predictedSentiment,
      );

      final confidence = created.confidence != null
          ? ' (${(created.confidence! * 100).toStringAsFixed(0)}%)'
          : '';

      final message = prediction == 'unclassified'
          ? 'Review submitted! AI prediction unavailable.'
          : 'Review submitted! AI Prediction: '
              '${prediction.toUpperCase()}$confidence';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppTheme.primary,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open the review form. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _openingDialog = false;
        });
      }
    }
  }

  // ==========================================================
  // MAIN RESPONSIVE LAYOUT
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),

        const SizedBox(height: 16),

        FutureBuilder<List<Review>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState !=
                ConnectionState.done) {
              return _buildLoadingState();
            }

            if (snapshot.hasError) {
              return _buildErrorState();
            }

            final reviews = snapshot.data ?? <Review>[];

            if (reviews.isEmpty) {
              return _buildEmptyState();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSentimentSummary(reviews),

                const SizedBox(height: 20),

                _buildReviewsHeading(reviews.length),

                const SizedBox(height: 12),

                for (final review in reviews)
                  _ReviewTile(review: review),
              ],
            );
          },
        ),
      ],
    );
  }

  // ==========================================================
  // REVIEW SECTION HEADER
  // ==========================================================

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: AppTheme.mediumRadius,
              ),
              child: const Icon(
                Icons.forum_outlined,
                color: AppTheme.primary,
                size: 22,
              ),
            ),

            const SizedBox(width: 11),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Community Feedback',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textDark,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    _canWriteReview
                        ? 'Share your experience with others.'
                        : 'Explore community reviews and AI sentiment insights.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            IconButton(
              tooltip: 'Refresh reviews',
              onPressed: _loadReviews,
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // RBAC: Customer-only Write Review button.
        if (_canWriteReview)
          ElevatedButton.icon(
            onPressed: _openingDialog
                ? null
                : _openWriteReviewDialog,
            icon: const Icon(
              Icons.rate_review_rounded,
              size: 19,
            ),
            label: const Text(
              'Write a Review',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 46),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              shape: const RoundedRectangleBorder(
                borderRadius: AppTheme.mediumRadius,
              ),
            ),
          )
        else
          _buildReadOnlyNotice(),
      ],
    );
  }

  // ==========================================================
  // READ-ONLY REVIEW ACCESS NOTICE
  // ==========================================================

  Widget _buildReadOnlyNotice() {
    final String message;

    if (!AuthService.isLoggedIn) {
      message =
          'Sign in with a Customer account to submit a review.';
    } else if (!AuthService.isProfileVerified) {
      message =
          'Account permissions are unavailable. '
          'Please refresh your profile or sign in again.';
    } else {
      message =
          'Your ${AuthService.roleDisplayName} account '
          'has read-only access to community reviews.';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppTheme.primary,
            size: 19,
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: AppTheme.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // LOADING STATE
  // ==========================================================

  Widget _buildLoadingState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          CircularProgressIndicator(
            color: AppTheme.primary,
            strokeWidth: 3,
          ),

          SizedBox(height: 14),

          Text(
            'Loading customer feedback...',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // ERROR STATE
  // ==========================================================

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.dangerLight,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.danger.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                color: AppTheme.danger,
                size: 24,
              ),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Reviews Unavailable',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.danger,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          const Text(
            'Unable to load customer reviews. '
            'Please check your server connection '
            'and try again.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppTheme.textBody,
            ),
          ),

          const SizedBox(height: 10),

          TextButton.icon(
            onPressed: _loadReviews,
            icon: const Icon(
              Icons.refresh_rounded,
              size: 17,
            ),
            label: const Text('Retry Connection'),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.danger,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // EMPTY REVIEW STATE
  // ==========================================================

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.largeRadius,
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.rate_review_outlined,
              size: 33,
              color: AppTheme.primary,
            ),
          ),

          const SizedBox(height: 14),

          const Text(
            'No reviews yet',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            _canWriteReview
                ? 'Be the first to share your experience '
                    'and help others discover local businesses.'
                : 'Customer feedback will appear here '
                    'once reviews are submitted.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppTheme.textMuted,
            ),
          ),

          // RBAC: Hide the empty-state review button as well.
          if (_canWriteReview) ...[
            const SizedBox(height: 16),

            OutlinedButton.icon(
              onPressed: _openingDialog
                  ? null
                  : _openWriteReviewDialog,
              icon: const Icon(
                Icons.edit_note_rounded,
                size: 19,
              ),
              label: const Text(
                'Write the First Review',
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================================
  // AI SENTIMENT SUMMARY
  // Actual backend predictions and review ratings.
  // ==========================================================

  Widget _buildSentimentSummary(List<Review> reviews) {
    final counts = <String, int>{
      'positive': 0,
      'neutral': 0,
      'negative': 0,
      'unclassified': 0,
    };

    for (final review in reviews) {
      final key = _sentimentKey(
        review.predictedSentiment,
      );

      counts[key] = counts[key]! + 1;
    }

    final totalCount = reviews.length;

    final average = reviews.fold<double>(
          0,
          (sum, review) => sum + review.rating,
        ) /
        totalCount;

    final positive = counts['positive']!;
    final neutral = counts['neutral']!;
    final negative = counts['negative']!;
    final unclassified = counts['unclassified']!;

    final positivePct =
        (positive / totalCount * 100).round();

    final syntheticCount = reviews
        .where((review) => review.isSynthetic)
        .length;

    final nonSyntheticCount =
        totalCount - syntheticCount;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.largeRadius,
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // PREMIUM EMERALD RATING SUMMARY
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: AppTheme.mediumRadius,
              boxShadow: AppTheme.softShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.gold,
                      size: 19,
                    ),

                    SizedBox(width: 8),

                    Expanded(
                      child: Text(
                        'AI SENTIMENT OVERVIEW',
                        style: TextStyle(
                          color: AppTheme.gold,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final isWide = width >= 270;

                    const gap = 14.0;

                    final itemWidth = isWide
                        ? (width - gap) / 2
                        : width;

                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        SizedBox(
                          width: itemWidth,
                          child: _buildAverageRating(
                            average,
                            totalCount,
                          ),
                        ),

                        SizedBox(
                          width: itemWidth,
                          child: _buildPositiveScore(
                            positivePct,
                            positive,
                            totalCount,
                          ),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 18),

                // STACKED SENTIMENT PROGRESS BAR
                ClipRRect(
                  borderRadius: AppTheme.pillRadius,
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        for (final entry in counts.entries)
                          if (entry.value > 0)
                            Expanded(
                              flex: entry.value,
                              child: ColoredBox(
                                color: entry.key == 'positive'
                                    ? const Color(0xFF5ED59A)
                                    : entry.key == 'negative'
                                        ? const Color(0xFFF48B95)
                                        : entry.key == 'neutral'
                                            ? const Color(0xFFA3ADB8)
                                            : const Color(0xFFD6DEE4),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Distribution of AI sentiment predictions',
                  style: TextStyle(
                    color: Color(0xFFD4EAE4),
                    fontSize: 10.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Sentiment Breakdown',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
          ),

          const SizedBox(height: 14),

          _buildSentimentRow(
            label: 'Positive',
            icon: Icons.sentiment_satisfied_alt,
            count: positive,
            total: totalCount,
            color: AppTheme.success,
          ),

          const SizedBox(height: 14),

          _buildSentimentRow(
            label: 'Neutral',
            icon: Icons.sentiment_neutral,
            count: neutral,
            total: totalCount,
            color: const Color(0xFF64748B),
          ),

          const SizedBox(height: 14),

          _buildSentimentRow(
            label: 'Negative',
            icon: Icons.sentiment_dissatisfied,
            count: negative,
            total: totalCount,
            color: AppTheme.danger,
          ),

          if (unclassified > 0) ...[
            const SizedBox(height: 14),

            _buildSentimentRow(
              label: 'Unclassified',
              icon: Icons.help_outline_rounded,
              count: unclassified,
              total: totalCount,
              color: const Color(0xFF64748B),
            ),
          ],

          const SizedBox(height: 16),

          // REVIEW DATA TRANSPARENCY
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: AppTheme.mediumRadius,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.primary,
                      size: 18,
                    ),

                    SizedBox(width: 7),

                    Expanded(
                      child: Text(
                        'About these results',
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 7),

                const Text(
                  'Sentiment is predicted from review text. '
                  'Star ratings are selected by users. '
                  'These are separate measures.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: AppTheme.textBody,
                  ),
                ),

                if (syntheticCount > 0) ...[
                  const SizedBox(height: 9),

                  Text(
                    '$nonSyntheticCount non-synthetic '
                    'and $syntheticCount synthetic '
                    'review(s) are included in this summary.',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppTheme.textBody,
                    ),
                  ),

                  const SizedBox(height: 5),

                  const Text(
                    'Synthetic reviews are labeled '
                    'as testing data below.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.4,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // OVERALL STAR RATING
  // ==========================================================

  Widget _buildAverageRating(
    double average,
    int count,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Overall Rating',
          style: TextStyle(
            color: Color(0xFFB5D8CC),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 5),

        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 5,
          children: [
            Text(
              average.toStringAsFixed(1),
              style: const TextStyle(
                fontSize: 36,
                height: 1.2,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -1,
              ),
            ),

            const Text(
              '/ 5.0',
              style: TextStyle(
                color: Color(0xFFB5D8CC),
                fontSize: 12,
              ),
            ),
          ],
        ),

        const SizedBox(height: 6),

        Wrap(
          spacing: 2,
          children: List.generate(5, (index) {
            final star = index + 1;

            return Icon(
              average >= star
                  ? Icons.star_rounded
                  : average >= star - 0.5
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded,
              color: const Color(0xFFE9B85D),
              size: 18,
            );
          }),
        ),

        const SizedBox(height: 8),

        Text(
          '$count total review${count == 1 ? '' : 's'}',
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFFD4EAE4),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // POSITIVE FEEDBACK SCORE
  // ==========================================================

  Widget _buildPositiveScore(
    int percentage,
    int positiveCount,
    int total,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.sentiment_satisfied_alt,
            size: 25,
            color: Color(0xFFB5E7D7),
          ),

          const SizedBox(height: 6),

          Text(
            '$percentage%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.w900,
            ),
          ),

          const Text(
            'Positive Feedback',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB5E7D7),
            ),
          ),

          const SizedBox(height: 5),

          Text(
            '$positiveCount of $total reviews',
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFFD4EAE4),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // INDIVIDUAL SENTIMENT PROGRESS BAR
  // ==========================================================

  Widget _buildSentimentRow({
    required String label,
    required IconData icon,
    required int count,
    required int total,
    required Color color,
  }) {
    final fraction = total > 0 ? count / total : 0.0;

    final percentage = (fraction * 100).round();

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: AppTheme.smallRadius,
              ),
              child: Icon(
                icon,
                color: color,
                size: 18,
              ),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),

            Text(
              '$count',
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11,
              ),
            ),

            const SizedBox(width: 8),

            Text(
              '$percentage%',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),

        const SizedBox(height: 6),

        ClipRRect(
          borderRadius: AppTheme.pillRadius,
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: AppTheme.border,
            color: color,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // REVIEW LIST HEADING
  // ==========================================================

  Widget _buildReviewsHeading(int count) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Customer Feedback',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 5,
          ),
          decoration: const BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: AppTheme.pillRadius,
          ),
          child: Text(
            '$count Reviews',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// PREMIUM INDIVIDUAL REVIEW CARD
// ============================================================

class _ReviewTile extends StatelessWidget {
  final Review review;

  const _ReviewTile({
    required this.review,
  });

  @override
  Widget build(BuildContext context) {
    final sentiment = _sentimentKey(
      review.predictedSentiment,
    );

    final accent = _sentimentColor(sentiment);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // SENTIMENT COLOR ACCENT
          SizedBox(
            height: 4,
            child: ColoredBox(color: accent),
          ),

          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // REVIEW HEADER
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.10),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        review.isSynthetic
                            ? Icons.science_outlined
                            : Icons.person_outline_rounded,
                        color: accent,
                        size: 20,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            review.isSynthetic
                                ? 'Sample Feedback'
                                : 'Community Review',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textDark,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Wrap(
                            spacing: 2,
                            children: List.generate(5, (index) {
                              final star = index + 1;

                              return Icon(
                                review.rating >= star
                                    ? Icons.star_rounded
                                    : review.rating >= star - 0.5
                                        ? Icons.star_half_rounded
                                        : Icons.star_outline_rounded,
                                color: const Color(0xFFE5A52C),
                                size: 15,
                              );
                            }),
                          ),
                        ],
                      ),
                    ),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: const BoxDecoration(
                        color: AppTheme.goldLight,
                        borderRadius: AppTheme.smallRadius,
                      ),
                      child: Text(
                        '${review.rating.toStringAsFixed(1)}/5',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF956023),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ORIGINAL REVIEW TEXT
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: AppTheme.surfaceContainerLow,
                    borderRadius: AppTheme.smallRadius,
                  ),
                  child: Text(
                    review.text,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.6,
                      color: AppTheme.textBody,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                const Divider(
                  height: 1,
                  color: AppTheme.borderLight,
                ),

                const SizedBox(height: 11),

                // AI PREDICTION AND REVIEW LANGUAGE
                Wrap(
                  spacing: 7,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (sentiment != 'unclassified')
                      SentimentBadge(
                        sentiment: sentiment,
                        confidence: review.confidence,
                      )
                    else
                      _buildMetadataChip(
                        icon: Icons.help_outline_rounded,
                        label: 'Unclassified',
                        color: AppTheme.textMuted,
                      ),

                    if (review.language.isNotEmpty)
                      _buildMetadataChip(
                        icon: Icons.translate_rounded,
                        label: review.language.toUpperCase(),
                        color: AppTheme.primary,
                      ),
                  ],
                ),

                // AI PREDICTION CONFIDENCE
                if (review.confidence != null &&
                    sentiment != 'unclassified') ...[
                  const SizedBox(height: 12),

                  _buildConfidenceBar(
                    review.confidence!.toDouble(),
                    accent,
                  ),
                ],

                // SYNTHETIC REVIEW LABEL
                if (review.isSynthetic) ...[
                  const SizedBox(height: 12),

                  _buildSyntheticNotice(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // METADATA CHIP
  // ==========================================================

  Widget _buildMetadataChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: AppTheme.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: color,
          ),

          const SizedBox(width: 5),

          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // AI PREDICTION CONFIDENCE
  // Confidence is not overall model accuracy.
  // ==========================================================

  Widget _buildConfidenceBar(
    double confidence,
    Color accent,
  ) {
    if (!confidence.isFinite ||
        confidence < 0 ||
        confidence > 1) {
      return const SizedBox.shrink();
    }

    final percentage =
        (confidence * 100).toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.psychology_outlined,
              size: 16,
              color: accent,
            ),

            const SizedBox(width: 5),

            const Expanded(
              child: Text(
                'AI Prediction Confidence',
                style: TextStyle(
                  fontSize: 10.5,
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            Text(
              '$percentage%',
              style: TextStyle(
                fontSize: 11.5,
                color: accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        ClipRRect(
          borderRadius: AppTheme.pillRadius,
          child: LinearProgressIndicator(
            value: confidence,
            minHeight: 6,
            color: accent,
            backgroundColor: AppTheme.border,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // SYNTHETIC REVIEW NOTICE
  // ==========================================================

  Widget _buildSyntheticNotice() {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: const BoxDecoration(
        color: AppTheme.goldLight,
        borderRadius: AppTheme.smallRadius,
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.science_outlined,
            size: 16,
            color: Color(0xFF956023),
          ),

          SizedBox(width: 6),

          Expanded(
            child: Text(
              'Synthetic review — for testing purposes.',
              style: TextStyle(
                fontSize: 10.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: Color(0xFF956023),
              ),
            ),
          ),
        ],
      ),
    );
  }
}