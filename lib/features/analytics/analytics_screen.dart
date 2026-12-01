import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/review.dart';
import 'package:venue_vendor_finder/data/models/vendor.dart';
import 'package:venue_vendor_finder/data/models/venue.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/data/services/review_service.dart';

// ============================================================
// ANALYTICS COLORS
// ============================================================

const _posColor = Color(0xFF16834A);
const _neuColor = Color(0xFF64748B);
const _negColor = Color(0xFFD85066);
const _unknownColor = Color(0xFFBAC5CF);
const _goldColor = Color(0xFF956023);
const _blueColor = Color(0xFF2563EB);

const _sentimentColors = <String, Color>{
  'positive': _posColor,
  'neutral': _neuColor,
  'negative': _negColor,
  'unclassified': _unknownColor,
};

const _languageColors = <String, Color>{
  'Bisaya': Color(0xFF064E45),
  'Tagalog': Color(0xFFB88A43),
  'English': Color(0xFF378578),
  'Mixed': Color(0xFF7291AE),
  'Other / Unknown': Color(0xFF94A3B8),
};

// ============================================================
// ANALYTICS DATA MODEL
// ============================================================

class AnalyticsData {
  final List<Review> reviews;
  final Map<String, String> vendorCategory;
  final Map<String, String> vendorName;
  final Map<String, String> venueName;

  AnalyticsData({
    required this.reviews,
    required this.vendorCategory,
    required this.vendorName,
    required this.venueName,
  });
}

enum _ReviewScope {
  all,
  nonSynthetic,
  synthetic,
}

// ============================================================
// MAIN ANALYTICS SCREEN
// ============================================================

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() =>
      _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late Future<AnalyticsData> _future;

  _ReviewScope _scope = _ReviewScope.all;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  // ==========================================================
  // ORIGINAL BACKEND DATA LOADING
  // ==========================================================

  Future<AnalyticsData> _load() async {
    final data = LocalDataService();

    final results = await Future.wait<dynamic>([
      data.loadVendors(),
      data.loadVenues(),
      ReviewService().allReviewsWithPredictions(),
    ]);

    final vendors = results[0] as List<Vendor>;
    final venues = results[1] as List<Venue>;
    final reviews = results[2] as List<Review>;

    return AnalyticsData(
      reviews: reviews,
      vendorCategory: {
        for (final vendor in vendors)
          vendor.id: vendor.category,
      },
      vendorName: {
        for (final vendor in vendors)
          vendor.id: vendor.businessName,
      },
      venueName: {
        for (final venue in venues)
          venue.id: venue.name,
      },
    );
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    final future = _load();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // FutureBuilder displays connection errors.
    }
  }

  // ==========================================================
  // REVIEW DATA FILTERING
  // ==========================================================

  List<Review> _filterReviews(List<Review> reviews) {
    switch (_scope) {
      case _ReviewScope.nonSynthetic:
        return reviews
            .where((review) => !review.isSynthetic)
            .toList();

      case _ReviewScope.synthetic:
        return reviews
            .where((review) => review.isSynthetic)
            .toList();

      case _ReviewScope.all:
        return reviews;
    }
  }

  String get _scopeLabel {
    switch (_scope) {
      case _ReviewScope.nonSynthetic:
        return 'Non-Synthetic Reviews';

      case _ReviewScope.synthetic:
        return 'Synthetic Reviews';

      case _ReviewScope.all:
        return 'All Reviews';
    }
  }

  // ==========================================================
  // MAIN SCREEN
  // ONLY ONE REFRESH BUTTON IN THE APP BAR
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,

      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppTheme.textDark,
        elevation: 0,
        titleSpacing: 16,
        toolbarHeight: 64,

        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: AppTheme.smallRadius,
              ),
              child: const Icon(
                Icons.analytics_rounded,
                color: Colors.white,
                size: 23,
              ),
            ),

            const SizedBox(width: 11),

            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Analytics & Insights',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Caraga Regional Sentiment Intelligence',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // MAIN REFRESH BUTTON RETAINED
        actions: [
          IconButton(
            tooltip: 'Refresh analytics',
            onPressed: _loadData,
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(width: 8),
        ],

        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            color: AppTheme.border,
          ),
        ),
      ),

      body: FutureBuilder<AnalyticsData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState !=
              ConnectionState.done) {
            return _buildLoadingState();
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return _buildErrorState();
          }

          return _buildDashboard(snapshot.data!);
        },
      ),
    );
  }

  // ==========================================================
  // MAIN DASHBOARD AND COMPUTED STATISTICS
  // ==========================================================

  Widget _buildDashboard(AnalyticsData data) {
    final reviews = _filterReviews(data.reviews);
    final counts = _counts(reviews);
    final total = reviews.length;

    final analyzed =
        counts['positive']! +
        counts['neutral']! +
        counts['negative']!;

    final positive = counts['positive']!;

    final averageRating = total == 0
        ? null
        : reviews.fold<double>(
              0,
              (sum, review) => sum + review.rating,
            ) /
            total;

    // Missing or invalid confidence scores are excluded.
    final confidences = <double>[];

    for (final review in reviews) {
      final confidence = review.confidence;

      if (confidence != null &&
          confidence.isFinite &&
          confidence >= 0 &&
          confidence <= 1) {
        confidences.add(confidence.toDouble());
      }
    }

    final averageConfidence = confidences.isEmpty
        ? null
        : confidences.reduce((a, b) => a + b) /
            confidences.length;

    final lowConfidence =
        confidences.where((value) => value < 0.60).length;

    final missingConfidence =
        total - confidences.length;

    final syntheticCount = reviews
        .where((review) => review.isSynthetic)
        .length;

    final nonSyntheticCount =
        total - syntheticCount;

    final languageCounts = _languageCounts(reviews);

    // Group vendor reviews by category.
    final byCategory = <String, List<Review>>{};

    for (final review in reviews) {
      if (review.entityType != 'vendor') continue;

      final category =
          data.vendorCategory[review.entityId] ??
              'Category unavailable';

      byCategory
          .putIfAbsent(category, () => [])
          .add(review);
    }

    final topVenues = _topByRating(
      reviews,
      'venue',
      5,
    );

    final topVendors = _topByRating(
      reviews,
      'vendor',
      5,
    );

    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppTheme.primary,
      backgroundColor: AppTheme.surface,

      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile =
              constraints.maxWidth < 650;

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),

            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 24,
              18,
              isMobile ? 14 : 24,
              28,
            ),

            children: [
              _buildHero(total),

              const SizedBox(height: 18),

              _buildScopeFilters(data.reviews.length),

              const SizedBox(height: 18),

              _buildKpiGrid(
                venueCount: data.venueName.length,
                vendorCount: data.vendorName.length,
                totalReviews: total,
                analyzedReviews: analyzed,
                averageRating: averageRating,
                averageConfidence: averageConfidence,
                confidenceCount: confidences.length,
                positiveCount: positive,
              ),

              const SizedBox(height: 18),

              _buildDataTransparencyCard(
                total: total,
                synthetic: syntheticCount,
                nonSynthetic: nonSyntheticCount,
              ),

              const SizedBox(height: 20),

              _buildResponsivePanels(
                left: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    _buildOverallSentimentCard(
                      counts: counts,
                      total: total,
                      lowConfidence: lowConfidence,
                      confidenceCount: confidences.length,
                      missingConfidence: missingConfidence,
                    ),

                    const SizedBox(height: 18),

                    _buildCategorySentimentCard(
                      byCategory,
                    ),
                  ],
                ),

                right: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    _buildLanguageCard(
                      languageCounts,
                      total,
                    ),

                    const SizedBox(height: 18),

                    _buildLeaderboardCard(
                      title: 'Top 5 Venues',
                      subtitle:
                          'Ranked by average star rating',
                      icon: Icons.villa_outlined,
                      items: topVenues,
                      nameLookup: data.venueName,
                    ),

                    const SizedBox(height: 18),

                    _buildLeaderboardCard(
                      title: 'Top 5 Vendors',
                      subtitle:
                          'Ranked by average star rating',
                      icon: Icons.storefront_outlined,
                      items: topVendors,
                      nameLookup: data.vendorName,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              _buildMethodologyCard(),

              const SizedBox(height: 22),

              const Text(
                'Caraga Region • AI-Powered Sentiment Analytics',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================
  // PREMIUM DASHBOARD HERO
  // DUPLICATE REFRESH BUTTON REMOVED
  // ==========================================================

  Widget _buildHero(int total) {
    return Container(
      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: AppTheme.extraLargeRadius,
        boxShadow: AppTheme.floatingShadow,
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(
                    alpha: 0.12,
                  ),
                  borderRadius: AppTheme.mediumRadius,
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: AppTheme.gold,
                  size: 28,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          const Text(
            'CARAGA REGIONAL INTELLIGENCE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: AppTheme.gold,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Analytics & Insights',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
              height: 1.2,
            ),
          ),

          const SizedBox(height: 9),

          const Text(
            'Understand customer experiences, discover '
            'sentiment trends, and explore venue and '
            'vendor performance across Caraga.',
            style: TextStyle(
              color: Color(0xFFD4EAE4),
              fontSize: 13,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 18),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _heroChip(
                icon: Icons.auto_awesome_rounded,
                label: 'AI Sentiment Analysis',
              ),
              _heroChip(
                icon: Icons.storage_rounded,
                label: '$total selected reviews',
              ),
              _heroChip(
                icon: Icons.location_on_outlined,
                label: 'Region XIII',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroChip({
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: AppTheme.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: AppTheme.gold,
            size: 14,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // REVIEW DATASET FILTERS
  // ==========================================================

  Widget _buildScopeFilters(int availableReviews) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 18,
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Review Data Scope',
            style: TextStyle(
              color: AppTheme.textDark,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            'Choose which reviews to include. '
            '$availableReviews reviews available.',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.textMuted,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _scopeChip(
                _ReviewScope.all,
                'All Reviews',
                Icons.apps_rounded,
              ),
              _scopeChip(
                _ReviewScope.nonSynthetic,
                'Non-Synthetic',
                Icons.people_outline,
              ),
              _scopeChip(
                _ReviewScope.synthetic,
                'Synthetic',
                Icons.science_outlined,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _scopeChip(
    _ReviewScope scope,
    String label,
    IconData icon,
  ) {
    final selected = _scope == scope;

    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      label: Text(label),

      avatar: Icon(
        icon,
        size: 16,
        color: selected
            ? Colors.white
            : AppTheme.primary,
      ),

      selectedColor: AppTheme.primary,
      backgroundColor: AppTheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,

      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: selected
            ? Colors.white
            : AppTheme.primary,
      ),

      side: BorderSide(
        color: selected
            ? AppTheme.primary
            : AppTheme.border,
      ),

      shape: const RoundedRectangleBorder(
        borderRadius: AppTheme.pillRadius,
      ),

      onSelected: (_) {
        setState(() {
          _scope = scope;
        });
      },
    );
  }

  // ==========================================================
  // RESPONSIVE KPI STATISTICS GRID
  // ==========================================================

  Widget _buildKpiGrid({
    required int venueCount,
    required int vendorCount,
    required int totalReviews,
    required int analyzedReviews,
    required double? averageRating,
    required double? averageConfidence,
    required int confidenceCount,
    required int positiveCount,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 1050
            ? 3
            : width >= 320
                ? 2
                : 1;

        const gap = 12.0;

        final cardWidth =
            (width - gap * (columns - 1)) / columns;

        final cards = [
          _kpiCard(
            title: 'Active Venues',
            value: '$venueCount',
            subtitle: 'Current public directory',
            icon: Icons.villa_outlined,
            accent: AppTheme.primary,
          ),

          _kpiCard(
            title: 'Active Vendors',
            value: '$vendorCount',
            subtitle: 'Current public directory',
            icon: Icons.storefront_outlined,
            accent: AppTheme.primary,
          ),

          _kpiCard(
            title: 'Total Reviews',
            value: '$totalReviews',
            subtitle: '$analyzedReviews classified by AI',
            icon: Icons.reviews_outlined,
            accent: AppTheme.primary,
          ),

          _kpiCard(
            title: 'Average Rating',
            value: averageRating == null
                ? 'N/A'
                : averageRating.toStringAsFixed(1),
            unit: averageRating == null ? '' : '/ 5',
            subtitle: 'Selected review ratings',
            icon: Icons.star_rounded,
            accent: _goldColor,
          ),

          _kpiCard(
            title: 'AI Confidence',
            value: averageConfidence == null
                ? 'N/A'
                : '${(averageConfidence * 100).toStringAsFixed(1)}%',
            subtitle: '$confidenceCount valid scores',
            icon: Icons.psychology_outlined,
            accent: _blueColor,
          ),

          _kpiCard(
            title: 'Positive Feedback',
            value: totalReviews == 0
                ? 'N/A'
                : _percent(positiveCount, totalReviews),
            subtitle: '$positiveCount positive reviews',
            icon: Icons.sentiment_satisfied_alt,
            accent: _posColor,
          ),
        ];

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: card,
              ),
          ],
        );
      },
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
    String unit = '',
  }) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 160,
      ),
      padding: const EdgeInsets.all(15),

      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 18,
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: AppTheme.smallRadius,
            ),
            child: Icon(
              icon,
              color: accent,
              size: 21,
            ),
          ),

          const SizedBox(height: 11),

          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMuted,
            ),
          ),

          const SizedBox(height: 5),

          Wrap(
            spacing: 5,
            crossAxisAlignment:
                WrapCrossAlignment.center,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.7,
                  color: accent,
                  height: 1.2,
                ),
              ),
              if (unit.isNotEmpty)
                Text(
                  unit,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 7),

          Text(
            subtitle,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // TRANSPARENT DATASET INFORMATION
  // ==========================================================

  Widget _buildDataTransparencyCard({
    required int total,
    required int synthetic,
    required int nonSynthetic,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        gradient: AppTheme.softGradient,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppTheme.primary,
            size: 23,
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Data Scope: $_scopeLabel',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  '$nonSynthetic non-synthetic and '
                  '$synthetic synthetic reviews '
                  'are included in the selected '
                  'dataset ($total total).',
                  style: const TextStyle(
                    color: AppTheme.textBody,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Synthetic reviews are testing data. '
                  'Directory counts are independent '
                  'of the review filter.',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE DASHBOARD PANELS
  // ==========================================================

  Widget _buildResponsivePanels({
    required Widget left,
    required Widget right,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isWide = width >= 950;

        const gap = 18.0;

        final leftWidth = isWide
            ? (width - gap) * 0.55
            : width;

        final rightWidth = isWide
            ? width - gap - leftWidth
            : width;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              key: const ValueKey('analytics_left'),
              width: leftWidth,
              child: left,
            ),
            SizedBox(
              key: const ValueKey('analytics_right'),
              width: rightWidth,
              child: right,
            ),
          ],
        );
      },
    );
  }

  // ==========================================================
  // REUSABLE ANALYTICS PANEL
  // ==========================================================

  Widget _panel({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),

      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 20,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: AppTheme.smallRadius,
                ),
                child: Icon(
                  icon,
                  color: AppTheme.primary,
                  size: 21,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          const Divider(
            height: 1,
            color: AppTheme.borderLight,
          ),

          const SizedBox(height: 18),

          child,
        ],
      ),
    );
  }

  // ==========================================================
  // OVERALL SENTIMENT DONUT CHART
  // ==========================================================

  Widget _buildOverallSentimentCard({
    required Map<String, int> counts,
    required int total,
    required int lowConfidence,
    required int confidenceCount,
    required int missingConfidence,
  }) {
    return _panel(
      title: 'Overall Sentiment',
      subtitle: 'Distribution of AI-classified feedback',
      icon: Icons.donut_large_rounded,

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 230,
              ),

              child: AspectRatio(
                aspectRatio: 1,

                child: Semantics(
                  label:
                      'Sentiment distribution for $total reviews',

                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _SentimentDonutPainter(
                            counts: counts,
                          ),
                        ),
                      ),

                      FractionallySizedBox(
                        widthFactor: 0.65,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$total',
                                style: const TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.primary,
                                  letterSpacing: -1,
                                ),
                              ),
                            ),

                            const Text(
                              'Total Reviews',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          if (total == 0)
            const Text(
              'No reviews match the selected filter.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            )
          else ...[
            _StackedBar(
              counts: counts,
              height: 12,
            ),
            const SizedBox(height: 18),
          ],

          for (final entry in counts.entries)
            if (entry.key != 'unclassified' ||
                entry.value > 0)
              Padding(
                padding: const EdgeInsets.only(
                  bottom: 13,
                ),
                child: _buildDistributionRow(
                  label: _label(entry.key),
                  count: entry.value,
                  total: total,
                  color: _sentimentColors[entry.key]!,
                  icon: _sentimentIcon(entry.key),
                ),
              ),

          const SizedBox(height: 7),

          _buildConfidenceNotice(
            lowConfidence: lowConfidence,
            confidenceCount: confidenceCount,
            missingConfidence: missingConfidence,
          ),
        ],
      ),
    );
  }

  IconData _sentimentIcon(String sentiment) {
    switch (sentiment) {
      case 'positive':
        return Icons.sentiment_satisfied_alt;

      case 'neutral':
        return Icons.sentiment_neutral;

      case 'negative':
        return Icons.sentiment_dissatisfied;

      default:
        return Icons.help_outline_rounded;
    }
  }

  // ==========================================================
  // CONFIDENCE INFORMATION
  // ==========================================================

  Widget _buildConfidenceNotice({
    required int lowConfidence,
    required int confidenceCount,
    required int missingConfidence,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.psychology_outlined,
                color: AppTheme.primary,
                size: 19,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'AI Confidence Monitoring',
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            '$lowConfidence of $confidenceCount valid '
            'confidence scores are below the 60% threshold.',
            style: const TextStyle(
              color: AppTheme.textBody,
              fontSize: 12,
              height: 1.5,
            ),
          ),

          if (confidenceCount > 0) ...[
            const SizedBox(height: 6),

            Text(
              '${_percent(lowConfidence, confidenceCount)} '
              'of valid scores are below the threshold.',
              style: const TextStyle(
                color: _goldColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],

          const SizedBox(height: 6),

          Text(
            '$missingConfidence reviews have missing '
            'or invalid confidence values.',
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Prediction confidence is not model accuracy.',
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // LANGUAGE DISTRIBUTION
  // BISAYA, TAGALOG, ENGLISH AND MIXED
  // ==========================================================

  Widget _buildLanguageCard(
    Map<String, int> counts,
    int total,
  ) {
    return _panel(
      title: 'Language Distribution',
      subtitle: 'Language selected by review authors',
      icon: Icons.translate_rounded,

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          for (final entry in counts.entries)
            if (entry.key != 'Other / Unknown' ||
                entry.value > 0)
              Padding(
                padding: const EdgeInsets.only(
                  bottom: 16,
                ),
                child: _buildDistributionRow(
                  label: entry.key,
                  count: entry.value,
                  total: total,
                  color: _languageColors[entry.key]!,
                  icon: entry.key == 'Mixed'
                      ? Icons.translate_rounded
                      : Icons.chat_bubble_outline,
                ),
              ),

          Container(
            padding: const EdgeInsets.all(12),

            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: AppTheme.smallRadius,
            ),

            child: const Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.language_rounded,
                  color: AppTheme.primary,
                  size: 19,
                ),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Mixed includes reviews written '
                    'using a combination of languages.',
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 11.5,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // REUSABLE DISTRIBUTION BAR
  // ==========================================================

  Widget _buildDistributionRow({
    required String label,
    required int count,
    required int total,
    required Color color,
    required IconData icon,
  }) {
    final fraction = total == 0
        ? 0.0
        : count / total;

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 33,
              height: 33,

              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: AppTheme.smallRadius,
              ),

              child: Icon(
                icon,
                size: 19,
                color: color,
              ),
            ),

            const SizedBox(width: 9),

            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(width: 7),

            Text(
              '$count',
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11,
              ),
            ),

            const SizedBox(width: 9),

            Text(
              _percent(count, total),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        ClipRRect(
          borderRadius: AppTheme.pillRadius,

          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            backgroundColor: AppTheme.border,
            color: color,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // VENDOR CATEGORY SENTIMENT PERFORMANCE
  // ==========================================================

  Widget _buildCategorySentimentCard(
    Map<String, List<Review>> byCategory,
  ) {
    final entries = byCategory.entries.toList()
      ..sort((a, b) {
        final volume =
            b.value.length.compareTo(a.value.length);

        return volume != 0
            ? volume
            : a.key.compareTo(b.key);
      });

    return _panel(
      title: 'Sentiment by Vendor Category',
      subtitle: 'Feedback grouped by business classification',
      icon: Icons.bar_chart_rounded,

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final entry in _sentimentColors.entries)
                _chartLegend(
                  _label(entry.key),
                  entry.value,
                ),
            ],
          ),

          const SizedBox(height: 18),

          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(
                vertical: 20,
              ),
              child: Text(
                'No vendor reviews in this dataset.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                ),
              ),
            ),

          for (final entry in entries)
            _buildCategoryRow(
              entry.key,
              entry.value,
            ),
        ],
      ),
    );
  }

  Widget _chartLegend(
    String label,
    Color color,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),

        const SizedBox(width: 5),

        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: AppTheme.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryRow(
    String category,
    List<Review> reviews,
  ) {
    final counts = _counts(reviews);
    final total = reviews.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _label(category),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              Text(
                '$total reviews',
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),

          _StackedBar(
            counts: counts,
            height: 10,
          ),

          const SizedBox(height: 10),

          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              for (final entry in counts.entries)
                if (entry.key != 'unclassified' ||
                    entry.value > 0)
                  Text(
                    '${_label(entry.key)} '
                    '${_percent(entry.value, total)}',
                    style: TextStyle(
                      color: _sentimentColors[entry.key],
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // TOP 5 VENUES AND VENDORS
  // MINIMUM OF THREE REVIEWS RETAINED
  // ==========================================================

  Widget _buildLeaderboardCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<(String, double, int)> items,
    required Map<String, String> nameLookup,
  }) {
    return _panel(
      title: title,
      subtitle: '$subtitle • Minimum 3 reviews',
      icon: icon,

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(
                vertical: 18,
              ),
              child: Text(
                'No listings with at least 3 reviews '
                'in the selected dataset.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppTheme.textMuted,
                ),
              ),
            ),

          for (int index = 0;
              index < items.length;
              index++)
            _buildRankRow(
              rank: index + 1,
              item: items[index],
              nameLookup: nameLookup,
            ),
        ],
      ),
    );
  }

  Widget _buildRankRow({
    required int rank,
    required (String, double, int) item,
    required Map<String, String> nameLookup,
  }) {
    final knownName = nameLookup[item.$1];
    final name = knownName ?? 'Listing ${item.$1}';

    final rating = item.$2;
    final count = item.$3;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: rank == 1
            ? AppTheme.primaryLight
            : AppTheme.surfaceContainerLow,
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
      ),

      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,

            decoration: BoxDecoration(
              color: rank == 1
                  ? AppTheme.primary
                  : AppTheme.surface,
              borderRadius: AppTheme.smallRadius,
            ),

            child: rank == 1
                ? const Icon(
                    Icons.emoji_events_rounded,
                    color: AppTheme.gold,
                    size: 22,
                  )
                : Text(
                    '$rank',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  '$count reviews',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10.5,
                  ),
                ),

                if (knownName == null) ...[
                  const SizedBox(height: 4),

                  const Text(
                    'Not in current public directory',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 8),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 7,
            ),

            decoration: const BoxDecoration(
              color: Color(0xFFFEF3C7),
              borderRadius: AppTheme.smallRadius,
            ),

            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.star_rounded,
                  color: _goldColor,
                  size: 15,
                ),

                const SizedBox(width: 4),

                Text(
                  rating.toStringAsFixed(1),
                  style: const TextStyle(
                    color: _goldColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // ANALYTICS METHODOLOGY
  // ==========================================================

  Widget _buildMethodologyCard() {
    return _panel(
      title: 'Understanding These Results',
      subtitle: 'Analytics methodology and interpretation',
      icon: Icons.school_outlined,

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          _methodologyRow(
            icon: Icons.star_outline_rounded,
            title: 'Average Rating',
            description:
                'Arithmetic mean of the star ratings '
                'in the selected review dataset.',
          ),

          const SizedBox(height: 14),

          _methodologyRow(
            icon: Icons.auto_awesome_rounded,
            title: 'Sentiment Distribution',
            description:
                'Percentage of selected reviews classified '
                'as positive, neutral, negative, or unclassified.',
          ),

          const SizedBox(height: 14),

          _methodologyRow(
            icon: Icons.psychology_outlined,
            title: 'AI Prediction Confidence',
            description:
                'Average of valid model confidence scores. '
                'Missing and invalid values are excluded. '
                'This is not the overall model accuracy.',
          ),

          const SizedBox(height: 14),

          _methodologyRow(
            icon: Icons.leaderboard_outlined,
            title: 'Leaderboard Rankings',
            description:
                'Listings must have at least 3 selected '
                'reviews. Ranked by average rating, '
                'then review count when ratings are tied.',
          ),

          const SizedBox(height: 14),

          _methodologyRow(
            icon: Icons.science_outlined,
            title: 'Synthetic Testing Data',
            description:
                'Synthetic reviews are used for testing. '
                'Select Non-Synthetic to exclude them '
                'from review-based statistics.',
          ),
        ],
      ),
    );
  }

  Widget _methodologyRow({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,

          decoration: const BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: AppTheme.smallRadius,
          ),

          child: Icon(
            icon,
            color: AppTheme.primary,
            size: 18,
          ),
        ),

        const SizedBox(width: 11),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                description,
                style: const TextStyle(
                  color: AppTheme.textBody,
                  fontSize: 11.5,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // LOADING STATE
  // ==========================================================

  Widget _buildLoadingState() {
    return const Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: AppTheme.primary,
              strokeWidth: 3,
            ),

            SizedBox(height: 18),

            Text(
              'Loading Analytics & Insights',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textDark,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),

            SizedBox(height: 8),

            Text(
              'Retrieving review and sentiment data...',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // ERROR STATE
  // ==========================================================

  Widget _buildErrorState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 440,
          ),

          child: Container(
            padding: const EdgeInsets.all(24),

            decoration: AppTheme.premiumCard(
              color: AppTheme.surface,
              radius: 22,
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 70,
                  height: 70,

                  decoration: const BoxDecoration(
                    color: AppTheme.dangerLight,
                    shape: BoxShape.circle,
                  ),

                  child: const Icon(
                    Icons.cloud_off_rounded,
                    color: AppTheme.danger,
                    size: 35,
                  ),
                ),

                const SizedBox(height: 16),

                const Text(
                  'Analytics Unavailable',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 9),

                const Text(
                  'Unable to retrieve analytics data. '
                  'Check your backend server connection '
                  'and try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),

                const SizedBox(height: 18),

                ElevatedButton.icon(
                  onPressed: _loadData,
                  icon: const Icon(
                    Icons.refresh_rounded,
                  ),
                  label: const Text(
                    'Retry Connection',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // ACTUAL SENTIMENT DATA CALCULATIONS
  // ==========================================================

  Map<String, int> _counts(
    List<Review> reviews,
  ) {
    final counts = <String, int>{
      'positive': 0,
      'neutral': 0,
      'negative': 0,
      'unclassified': 0,
    };

    for (final review in reviews) {
      final value = (review.predictedSentiment ?? '')
          .trim()
          .toLowerCase();

      final key = counts.containsKey(value)
          ? value
          : 'unclassified';

      counts[key] = counts[key]! + 1;
    }

    return counts;
  }

  // ==========================================================
  // LANGUAGE COUNTS
  // ==========================================================

  Map<String, int> _languageCounts(
    List<Review> reviews,
  ) {
    final counts = <String, int>{
      'Bisaya': 0,
      'Tagalog': 0,
      'English': 0,
      'Mixed': 0,
      'Other / Unknown': 0,
    };

    for (final review in reviews) {
      final language =
          review.language.trim().toLowerCase();

      String key;

      switch (language) {
        case 'bisaya':
        case 'cebuano':
          key = 'Bisaya';
          break;

        case 'tagalog':
        case 'filipino':
          key = 'Tagalog';
          break;

        case 'english':
          key = 'English';
          break;

        case 'mixed':
          key = 'Mixed';
          break;

        default:
          key = 'Other / Unknown';
      }

      counts[key] = counts[key]! + 1;
    }

    return counts;
  }

  // ==========================================================
  // TOP LISTINGS BY AVERAGE RATING
  // ==========================================================

  List<(String, double, int)> _topByRating(
    List<Review> reviews,
    String type,
    int limit,
  ) {
    final sums = <String, double>{};
    final counts = <String, int>{};

    for (final review in reviews) {
      if (review.entityType != type) continue;

      final id = review.entityId;

      sums[id] =
          (sums[id] ?? 0) + review.rating;

      counts[id] =
          (counts[id] ?? 0) + 1;
    }

    final items = sums.keys
        .where((id) => counts[id]! >= 3)
        .map(
          (id) => (
            id,
            sums[id]! / counts[id]!,
            counts[id]!,
          ),
        )
        .toList();

    items.sort((a, b) {
      final ratingOrder =
          b.$2.compareTo(a.$2);

      if (ratingOrder != 0) {
        return ratingOrder;
      }

      final countOrder =
          b.$3.compareTo(a.$3);

      if (countOrder != 0) {
        return countOrder;
      }

      return a.$1.compareTo(b.$1);
    });

    return items.take(limit).toList();
  }

  String _percent(
    int count,
    int total,
  ) {
    if (total <= 0) return '0%';

    return '${(count * 100 / total).toStringAsFixed(0)}%';
  }

  String _label(String text) {
    if (text.trim().isEmpty) return 'Other';

    return text
        .replaceAll('_', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}'
              '${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }
}

// ============================================================
// CUSTOM SENTIMENT DONUT CHART
// NO ADDITIONAL PACKAGE REQUIRED
// ============================================================

class _SentimentDonutPainter extends CustomPainter {
  final Map<String, int> counts;

  _SentimentDonutPainter({
    required this.counts,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shortest = math.min(
      size.width,
      size.height,
    );

    if (shortest <= 0) return;

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final strokeWidth = shortest * 0.13;

    final radius =
        (shortest - strokeWidth) / 2 - 4;

    if (radius <= 0) return;

    final rect = Rect.fromCircle(
      center: center,
      radius: radius,
    );

    final backgroundPaint = Paint()
      ..color = AppTheme.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;

    canvas.drawCircle(
      center,
      radius,
      backgroundPaint,
    );

    final total = counts.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );

    if (total <= 0) return;

    double startAngle = -math.pi / 2;

    for (final entry in _sentimentColors.entries) {
      final count = counts[entry.key] ?? 0;

      if (count <= 0) continue;

      final sweepAngle =
          count / total * 2 * math.pi;

      final paint = Paint()
        ..color = entry.value
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..isAntiAlias = true;

      canvas.drawArc(
        rect,
        startAngle,
        sweepAngle,
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(
    covariant _SentimentDonutPainter oldDelegate,
  ) {
    for (final key in _sentimentColors.keys) {
      if (oldDelegate.counts[key] != counts[key]) {
        return true;
      }
    }

    return false;
  }
}

// ============================================================
// RESPONSIVE STACKED SENTIMENT BAR
// ============================================================

class _StackedBar extends StatelessWidget {
  final Map<String, int> counts;
  final double height;

  const _StackedBar({
    required this.counts,
    this.height = 10,
  });

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );

    if (total <= 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: AppTheme.border,
          borderRadius: BorderRadius.circular(
            height / 2,
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(
        height / 2,
      ),

      child: SizedBox(
        height: height,

        child: Row(
          children: [
            for (final entry in _sentimentColors.entries)
              if ((counts[entry.key] ?? 0) > 0)
                Expanded(
                  flex: counts[entry.key]!,
                  child: ColoredBox(
                    color: entry.value,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}